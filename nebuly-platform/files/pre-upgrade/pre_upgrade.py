"""Run the database migrations of an upgrade with nothing else using the databases.

Steps:
1. If the backend Deployment does not exist, the release is not installed yet (for
   example the first ArgoCD sync, which runs PreSync hooks): do nothing, the init
   containers of the new pods run the migrations.
2. If the ingestion worker and backend images do not change, there is nothing to
   migrate: do nothing, so that syncs and upgrades that only change values do not stop
   the platform. Disabled by ONLY_WHEN_IMAGES_CHANGE=false.
3. Delete the workloads that use the databases, with foreground propagation, which also
   kills any Job a CronJob is running, and wait until they and their pods are gone.
   Deleting rather than scaling to 0 or suspending lets the upgrade recreate them from
   the chart with any apply method (Helm client-side or server-side, Flux, ArgoCD),
   without field ownership conflicts.
4. Create the migration Jobs one after the other and wait for each to succeed.

Pods are found through their owner references, not labels: several workloads of the
chart share pod labels.

Environment:
    NAMESPACE: namespace of the release.
    BACKEND_DEPLOYMENT, WORKER_DEPLOYMENT: names of the Deployments whose images are compared.
    TARGET_IMAGES: JSON map {"backend": image, "worker": image} of the new version.
    ONLY_WHEN_IMAGES_CHANGE: "true" to skip everything when the images do not change.
    STOP_DEPLOYMENTS, STOP_CRONJOBS: JSON lists of the workloads to stop.
    MIGRATION_JOBS: JSON list of files, each holding a Job manifest as JSON, run in order.
    TIMEOUT_SECONDS: time budget of the whole hook.
"""

import json
import logging
import os
import sys
import time

from kubernetes import client, config
from kubernetes.client.rest import ApiException

POLL_SECONDS = 5
PROGRESS_LOG_SECONDS = 60

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
logger = logging.getLogger("pre-upgrade")


class HookError(Exception):
    pass


def _read(read_fn, name, namespace):
    try:
        return read_fn(name, namespace)
    except ApiException as e:
        if e.status == 404:
            return None
        raise


def _delete(delete_fn, name, namespace):
    try:
        delete_fn(name, namespace, body=client.V1DeleteOptions(propagation_policy="Foreground"))
    except ApiException as e:
        if e.status != 404:
            raise


def _owned_by(items, owner_uids):
    return [
        item
        for item in items
        if any(ref.uid in owner_uids for ref in (item.metadata.owner_references or []))
    ]


def _migrations_image(deployment):
    """Image of the `migrations` init container, else of the first container."""
    spec = deployment.spec.template.spec
    for container in spec.init_containers or []:
        if container.name == "migrations":
            return container.image
    return spec.containers[0].image


class Waiter:
    def __init__(self, timeout):
        self.deadline = time.monotonic() + timeout
        self.timeout = timeout
        self.last_log = 0.0

    def sleep(self, what):
        if time.monotonic() > self.deadline:
            raise HookError(f"timed out after {self.timeout}s waiting for {what}")
        time.sleep(POLL_SECONDS)

    def should_log(self):
        now = time.monotonic()
        if now - self.last_log >= PROGRESS_LOG_SECONDS:
            self.last_log = now
            return True
        return False


class Workload:
    def __init__(self, kind, name, read_fn, uid, list_children_fn):
        self.kind = kind
        self.name = name
        self.read_fn = read_fn
        self.uid = uid
        self.list_children_fn = list_children_fn
        # The owner and the ReplicaSets or Jobs seen so far: pods owned by any of them must go.
        self.owner_uids = {uid}

    def running_pods(self, namespace, core):
        children = _owned_by(self.list_children_fn(namespace).items, {self.uid})
        self.owner_uids.update(child.metadata.uid for child in children)
        return _owned_by(core.list_namespaced_pod(namespace).items, self.owner_uids)

    def exists(self, namespace):
        current = _read(self.read_fn, self.name, namespace)
        return current is not None and current.metadata.uid == self.uid


def stop_workloads(namespace, deployments, cronjobs, apps, batch, core, waiter):
    targets = [
        ("Deployment", name, apps.read_namespaced_deployment, apps.delete_namespaced_deployment,
         apps.list_namespaced_replica_set)
        for name in deployments
    ] + [
        ("CronJob", name, batch.read_namespaced_cron_job, batch.delete_namespaced_cron_job,
         batch.list_namespaced_job)
        for name in cronjobs
    ]
    pending = []
    for kind, name, read_fn, delete_fn, list_children_fn in targets:
        current = _read(read_fn, name, namespace)
        if current is None:
            logger.info("%s %s not found, nothing to stop", kind, name)
            continue
        logger.info("Deleting %s %s", kind, name)
        _delete(delete_fn, name, namespace)
        pending.append(Workload(kind, name, read_fn, current.metadata.uid, list_children_fn))

    while pending:
        still_pending = []
        for workload in pending:
            pods = workload.running_pods(namespace, core)
            if workload.exists(namespace) or pods:
                still_pending.append((workload, len(pods)))
        if not still_pending:
            break
        if waiter.should_log():
            for workload, pods in still_pending:
                logger.info("Waiting for %s %s to stop: %d pod(s) left", workload.kind, workload.name, pods)
        pending = [workload for workload, _ in still_pending]
        waiter.sleep("the workloads to stop")
    logger.info("Workloads stopped")


def _job_finished(job):
    for condition in job.status.conditions or []:
        if condition.status == "True" and condition.type in ("Complete", "Failed"):
            return condition.type
    return None


def _print_logs(job, namespace, core):
    for pod in _owned_by(core.list_namespaced_pod(namespace).items, {job.metadata.uid}):
        try:
            logs = core.read_namespaced_pod_log(pod.metadata.name, namespace)
        except ApiException as e:
            logger.warning("Cannot read the logs of pod %s: %s", pod.metadata.name, e.reason)
            continue
        print(f"----- logs of pod {pod.metadata.name} -----", flush=True)
        print(logs, flush=True)
        print(f"----- end of logs of pod {pod.metadata.name} -----", flush=True)


def run_job(manifest, namespace, batch, core, waiter):
    name = manifest["metadata"]["name"]

    previous = _read(batch.read_namespaced_job, name, namespace)
    if previous is not None:
        # A Job left by an earlier attempt: let a running one finish, never kill a migration.
        while previous is not None and _job_finished(previous) is None:
            if waiter.should_log():
                logger.info("Waiting for Job %s of an earlier attempt to finish", name)
            waiter.sleep(f"Job {name} of an earlier attempt")
            previous = _read(batch.read_namespaced_job, name, namespace)
        logger.info("Deleting Job %s of an earlier attempt", name)
        _delete(batch.delete_namespaced_job, name, namespace)
        while _read(batch.read_namespaced_job, name, namespace) is not None:
            waiter.sleep(f"Job {name} of an earlier attempt to be deleted")

    logger.info("Creating Job %s", name)
    job = batch.create_namespaced_job(namespace, manifest)
    while True:
        job = batch.read_namespaced_job(name, namespace)
        result = _job_finished(job)
        if result == "Complete":
            _print_logs(job, namespace, core)
            logger.info("Job %s succeeded", name)
            _delete(batch.delete_namespaced_job, name, namespace)
            return
        if result == "Failed":
            _print_logs(job, namespace, core)
            raise HookError(f"Job {name} failed. It is kept: see `kubectl -n {namespace} describe job {name}`")
        if waiter.should_log():
            logger.info("Waiting for Job %s", name)
        waiter.sleep(f"Job {name}")


def main():
    namespace = os.environ["NAMESPACE"]
    backend_name = os.environ["BACKEND_DEPLOYMENT"]
    worker_name = os.environ["WORKER_DEPLOYMENT"]
    target_images = json.loads(os.environ["TARGET_IMAGES"])
    only_when_images_change = os.environ.get("ONLY_WHEN_IMAGES_CHANGE", "true").lower() == "true"
    stop_deployments = json.loads(os.environ.get("STOP_DEPLOYMENTS") or "[]")
    stop_cronjobs = json.loads(os.environ.get("STOP_CRONJOBS") or "[]")
    migration_jobs = json.loads(os.environ.get("MIGRATION_JOBS") or "[]")
    waiter = Waiter(int(os.environ.get("TIMEOUT_SECONDS", "3600")))

    config.load_incluster_config()
    apps = client.AppsV1Api()
    batch = client.BatchV1Api()
    core = client.CoreV1Api()

    backend = _read(apps.read_namespaced_deployment, backend_name, namespace)
    if backend is None:
        logger.info(
            "Deployment %s not found: the release is not installed yet. Nothing to do, "
            "the init containers of the new pods run the migrations.",
            backend_name,
        )
        return 0

    worker = _read(apps.read_namespaced_deployment, worker_name, namespace)
    if only_when_images_change and worker is not None:
        live_images = {"backend": _migrations_image(backend), "worker": _migrations_image(worker)}
        if live_images == target_images:
            logger.info("The images do not change (%s): nothing to migrate.", live_images)
            return 0
        for key, image in target_images.items():
            if live_images.get(key) != image:
                logger.info("The %s image changes: %s -> %s", key, live_images.get(key), image)
    elif worker is None:
        logger.info("Deployment %s not found, for example after a failed upgrade: migrating.", worker_name)

    try:
        stop_workloads(namespace, stop_deployments, stop_cronjobs, apps, batch, core, waiter)
        for path in migration_jobs:
            with open(path) as f:
                run_job(json.load(f), namespace, batch, core, waiter)
    except HookError as e:
        # A migration Job still running is left to finish: the next upgrade waits for it.
        logger.error("%s. The stopped workloads start again with the next successful upgrade.", e)
        return 1

    logger.info("Migrations done")
    return 0


if __name__ == "__main__":
    sys.exit(main())
