# Changelog

## v1.116.1

### Breaking changes
* Remove the monitoring CronJob (`job-monitoring`) and the `monitoring` values. It was disabled by default, and its image is no longer published.
  * If you did not set `monitoring.enabled: true`, nothing changes.
  * If you did, the upgrade deletes the CronJob. Remove the `monitoring` block from your values: the chart now ignores it.

### Changes
* The ClickHouse operator keeps the ClickHouse volumes when ClickHouse is deleted, or when you lower its number of replicas. Before, it deleted them. ArgoCD no longer deletes them with the application either. The upgrade does not restart ClickHouse. Delete the volumes you do not need by hand: see "Uninstalling the Chart" in the README.
* The Strimzi operator can use up to 512Mi of memory, instead of 384Mi. The upgrade restarts the operator, not Kafka. If you set `strimzi.resources.limits.memory`, nothing changes.

### Fixes
* `helm uninstall` with `clickhouse.enabled` left ClickHouse running, and its namespace could not be deleted. The Kafka topics deployed by the chart could block the namespace too. A `pre-delete` hook now deletes them first, while their operators are still running. Upgrade to this version before you uninstall: the hook is part of the installed release.
  * ArgoCD runs the hook from version 3.3. With older versions, follow the manual steps in the README.
  * If you apply the chart with `helm template` and `kubectl apply`, keep `preUpgrade.enabled: false`, as the README already asks, or set `preDelete.enabled: false`. Otherwise the hook runs as a plain Job, and deletes ClickHouse and the Kafka topics.
* `auth.jwtSigningKey` is now used: the chart ignored it, and every login failed unless you added a key by hand. If you use `auth.existingSecret.name`, or did not set `auth.jwtSigningKey`, nothing changes.
  * If you set it and also added a different `jwt-key` to the `<release>-auth-service` Secret by hand, the upgrade replaces that key, and the users have to log in again. To avoid it, set `auth.jwtSigningKey` to the key in use.

## v1.116.0

### Breaking changes
* The legacy v1 frontend is removed: the chart no longer deploys the `<release>-frontend-v2` Deployment, Service and Ingress, served by default on `v2.<frontend host>`. Only the current frontend, on `frontend.ingress.hosts`, is left, and it no longer links to the old UI.
  * The `frontend.v2.*` values are removed. The chart ignores them if they are still set, so they don't block the upgrade.
  * The legacy URL is no longer added to the CORS origins of the backend and the auth service.
  * The frontend ConfigMap no longer has the `env.json` key, which only the legacy frontend read.

  Upgrade steps:
  * Before upgrading, make sure nobody uses the legacy URL any more: it stops working with the upgrade.
  * Remove `frontend.v2` from your values.
  * Helm and Flux delete the legacy resources during the upgrade. With ArgoCD, sync with pruning, or delete them by hand, otherwise the application stays OutOfSync.
  * Afterwards, remove the DNS record of the legacy host (`v2.<frontend host>`, or the host of `frontend.v2.rootUrl`), and its TLS certificate if you manage it yourself.

## v1.115.2

### Changes
* The ingestion worker and inference images move to v1.117.9. No value changes are needed.
* The processing no longer reads the `AGENT_CATEGORY_GENERATION_MODEL_DEPLOYMENT` environment variable, and always uses the tier 1 model deployment. If you set it in `primaryProcessing.env` or `ingestionWorker.env`, remove it.

## v1.115.1

### Features
* New value `backend.settings.langfuseTrustedHosts` (default empty): hosts of self-hosted Langfuse instances that the Langfuse integration can use although they are on a private network or served over http, for example a Langfuse in the same cluster.

## v1.115.0

### Breaking changes
* Upgrades now stop the workloads that use the databases while the migrations run (new `preUpgrade` values, enabled by default). Before, the migrations ran in the init containers of the ingestion worker and the backend while the backend scheduler and the processing kept running on the tables being migrated. See the Upgrades section of the README.
  * **Helm and Flux.** An upgrade that changes the ingestion worker or backend image runs `pre-upgrade` hooks:
    * A Job deletes the backend scheduler, the ingestion worker and the processing (the full-processing Deployment or the process-all CronJob). It kills every processing run in progress: process-all, reprocess and reset Jobs, including those started with `kubectl create job --from` or from the platform.
    * The ingestion worker migrations, then the backend migrations, run as Jobs.
    * The upgrade creates the workloads again.
    * The chart compares the images with the running ones (`lookup`), so other upgrades stop nothing (`preUpgrade.onlyWhenImagesChange`).
  * **ArgoCD.** Every sync deletes the backend scheduler and the processing, and kills the processing runs, in a `Sync` hook in wave 0. They come back once the ingestion worker (wave 1) and the backend (wave 3), whose init containers run the migrations, are ready. full-processing moves to wave 2, and the backend scheduler and the process-all CronJob to wave 4.
  * The workloads are stopped with `kubectl`, from the `registry.k8s.io/kubectl` image (`kubectl.image`).
  * The reprocess and reset Jobs now carry the release labels (`app.kubernetes.io/instance`, `app.kubernetes.io/name`, `app.kubernetes.io/part-of`), so that the hook can find them.

  Upgrade steps:
  * Helm: the upgrade now waits for the migrations, which can take several minutes. Pass a longer `--timeout` (for example `--timeout 60m`), and do not pass `--atomic` (`--rollback-on-failure` in Helm 4).
  * Flux: set `spec.timeout` in the `HelmRelease` (the Flux default is 5 minutes), and keep `spec.upgrade.remediation.retries` at `0`.
  * If your cluster cannot pull from `registry.k8s.io`, mirror the image and set `kubectl.image.repository`.
  * If a migration fails, the upgrade fails and the workloads stay stopped: fix the cause and run the upgrade again. Do not roll back.
  * Reprocess and reset runs in progress are killed by migrating upgrades, and by every ArgoCD sync: start them again afterwards.
  * To keep the previous behavior, set `preUpgrade.enabled: false`. Do so too if you render the chart with `helm template` and apply it with `kubectl`.
* The models sync (`aiModels.sync.enabled`) now starts at the beginning of installs and upgrades, and they no longer wait for it, so it runs while the migrations do. Before, it ran after the release was applied, so the full-processing pods could not start until it was done. When the model versions changed, an upgrade with `--wait` (or Flux, which waits by default) could time out, and an ArgoCD sync could hang, because the sync only started once the processing was ready.
  * The sync is now a suspended `<release>-models-sync` CronJob, never scheduled, rendered as a `pre-install`/`pre-upgrade` hook (ArgoCD `PreSync`) so that it holds the new model versions. A second hook, `<release>-models-sync-launcher`, starts a Job from it (`kubectl create job --from=cronjob/...`) without waiting for it, and replaces a sync still running from a previous upgrade.
  * The source credentials Secret is now a hook too, renamed `<release>-models-sync-credentials`. The `<release>-model-registry` Secret is still applied with the release: on a fresh install the sync waits for it, and an upgrade that changes the target registry credentials syncs with the previous ones (run the sync again by hand, see below).
  * ArgoCD: the previous `<release>-models-sync` Secret is no longer in the chart. Sync once with pruning, or delete it, otherwise the application stays OutOfSync.
  * The processing pods wait for the models: their `pre-start-models` init container fails and restarts until the sync is done.
  * A failed sync no longer fails the upgrade by itself, but the full-processing pods cannot start without the models. So an upgrade with `--wait` (or Flux) times out, and an ArgoCD sync waits at wave 2, until a sync succeeds. Check it with `kubectl get job <release>-models-sync` and its logs.
  * Hooks are not deleted by `helm uninstall`: the CronJob and the credentials Secret stay. The README shows how to remove them.
  * To run it again by hand: `kubectl delete job <release>-models-sync --ignore-not-found` then `kubectl create job <release>-models-sync --from=cronjob/<release>-models-sync`.
  * Mirror the `kubectl` image too (see above) if your cluster cannot pull from `registry.k8s.io`.

### Features
* New values: `preUpgrade.enabled`, `preUpgrade.onlyWhenImagesChange`, `preUpgrade.activeDeadlineSeconds`, `preUpgrade.workerMigrations.resources` and `preUpgrade.backendMigrations.resources`, and `kubectl.image`, `kubectl.podSecurityContext`, `kubectl.securityContext` and `kubectl.resources` for the hook Jobs that run `kubectl`.

## v1.114.3

### Features
* New values `backend.settings.commonSchema` and `backend.settings.commonAlembicTable`: the schema of the backend tables shared by every tenant (their names start with `nb_`) and the alembic table of their migrations. By default the tables go in the analytic database schema (`analyticDatabase.schema`) with the `alembic_version_common` alembic table, so no new schema or database permission is needed.

## v1.114.2

### Features
* New `fullProcessing.replicaCount` value (default `1`, must be `0` or `1`) for the full-processing Deployment, which had a fixed single replica. Set it to `0` to stop the processing without removing the Deployment.

## v1.114.0

### Features
* Loki now stores logs on its own persistent volume (`loki.loki.storage.type: filesystem`) instead of the bundled MinIO, which is no longer maintained and whose image can no longer be pulled. Loki needs no object storage by default. To use object storage instead (AWS S3, GCS, Azure Blob or any S3-compatible endpoint), set `loki.loki.storage` and the `object_store` of `loki.loki.schemaConfig` as documented in the [Loki chart](https://github.com/grafana-community/helm-charts/tree/main/charts/loki).
* The Loki dependency moved from `grafana/loki` 6.53 to the community chart `grafana-community/loki` 21.6, and the default Loki image from 3.6.5 to 3.7.11. The `grafana/loki` chart now targets Grafana Enterprise Logs only.
* The Loki gateway rolls out with `maxSurge: 0` and `maxUnavailable: 1` (`loki.gateway.deploymentStrategy`). Its pods have a required anti-affinity on the node hostname, so with the default rolling update the new pod could not be scheduled while the old one was running, and upgrades hung on single-node clusters. The old pod is now removed first, so the gateway is briefly unavailable during an upgrade.
* Grafana Alloy replaces Promtail as the log collector. It runs on every node, collects the same logs with the same labels, and sends them to the same destinations. New values: `telemetry.alloy.enabled`, `telemetry.alloy.sendLogs`, `telemetry.alloy.image` and `telemetry.alloy.resources`.
* The telemetry credentials used to send logs to Nebuly are now read from the telemetry secret (`telemetry.existingSecret` or the one the chart creates) instead of being written in plain text in the collector ConfigMap. Sending logs to Nebuly now also works with `telemetry.existingSecret`.
* The log collector is only deployed when its logs have a destination: `loki.enabled` or `telemetry.alloy.sendLogs`.
* The log collector ClusterRole now only grants read access to pods. It no longer needs nodes and services.
* New `telemetry.alloy.tolerations` value. When set, it replaces the default Alloy tolerations (the Azure spot taint, `primaryProcessing.tolerations` and `clickhouse.tolerations`), for example to add the `cloud.google.com/compute-class` taint on GKE. When not set, Alloy has the same tolerations as Promtail.
* New `telemetry.alloy.rbac.namespaced` value (default `false`). When true, Alloy gets a Role and RoleBinding in the release namespace instead of a ClusterRole and ClusterRoleBinding, and only discovers the pods of that namespace.
* Unlike Promtail, Alloy does not mount `/var/lib/docker/containers` from the host. It reads the pod logs from `/var/log/pods`, where containerd and CRI-O write them. The Docker path was only used by the Docker runtime (dockershim), which Kubernetes removed in 1.24, and the mount stopped the collector from running where `hostPath` volumes are restricted, such as GKE Autopilot.
* New `extraObjects` value: a list of extra Kubernetes objects deployed with the release, for resources the chart does not template (for example an `HTTPRoute`, an `ExternalSecret`, a `PodDisruptionBudget` or a GKE `ComputeClass`). Each item is a map or a string, rendered as a template.
* The ClickHouse user passwords are no longer written in plain text in the backend, ingestion and backup workloads or in the `ClickHouseInstallation`. The chart stores them in its ClickHouse secret, the workloads read them with `secretKeyRef`, and the `ClickHouseInstallation` references the secret (`valueFrom.secretKeyRef`). The operator passes the passwords to ClickHouse as env vars, so they no longer appear in the operator ConfigMaps either, and ClickHouse waits for the secret instead of starting without it.
* New `clickhouse.auth.existingSecret` value (`name`, `nebulyUserPasswordKey`, `backupsUserPasswordKey`) to read the ClickHouse user passwords from an existing secret, for example one synced by External Secrets. `clickhouse.auth.nebulyUser.password` and `clickhouse.auth.backupsUser.password` are then not used.
* The initial admin user password (`auth.adminUserPassword`) is stored in the auth-service secret and read with `secretKeyRef`, instead of being written in plain text in the Deployment. New `auth.existingSecret.adminUserPasswordKey` value to read it from the `auth.existingSecret` secret instead.
* New `podLabels` and `podAnnotations` values, added to every pod of the chart. Each component's own `podLabels` and `podAnnotations` are merged on top and win on a conflict. The pods that had none now have their own: `clickhouse`, `clickhouse.keeper`, `clickhouse.backups`, `kafka` (brokers, controllers and entity operator), `redis` and `telemetry.alloy`. The generate-db-events CronJob now also gets `backend.podLabels`, like its annotations. Subcharts (Loki, the operators, the OpenTelemetry collector) keep their own values.
* New `jobDefaults` value (`concurrencyPolicy`, `successfulJobsHistoryLimit`, `failedJobsHistoryLimit`, `ttlSecondsAfterFinished`) for every CronJob, and `ttlSecondsAfterFinished` for the hook Jobs. The scheduled CronJobs can override them with `primaryProcessing.cronJob`, `monitoring.cronJob` and `clickhouse.backups.cronJob`. Nothing is set by default, and the ClickHouse backup, restore and system log cleanup CronJobs keep `concurrencyPolicy: Forbid` unless their own value says otherwise.
* New `backend.openapiEnabled` value (default `false`) to serve the backend OpenAPI schema and docs.
* The backend and ingestion worker probes are now values: `backend.startupProbe`, `backend.livenessProbe`, `backend.readinessProbe` and `ingestionWorker.livenessProbe`. To replace a probe handler (for example `httpGet` with `exec`), set the default handler to `null`.
* New `primaryProcessing.initContainer.resources` and `fullProcessing.initContainer.resources` values for the `pre-start-models` init container, which had a hardcoded `cpu: 1` request. The default is still `cpu: 1`. Set it to `null` for no resources.
* New resource values for containers that had fixed or no resources: `frontend.v2.initContainer.resources` (the `populate-env-json` init container), `clickhouse.backups.resources` (the `clickhouse-backup` sidecar), `clickhouse.backups.jobResources` (the backup and restore CronJobs), and `kafka.entityOperator.topicOperator.resources` and `kafka.entityOperator.userOperator.resources`. Set a value to `null` for no resources.
* New `aiModels.sync.ephemeralVolume` value (`enabled`, `size`, `storageClassName`). When enabled, the models sync Job downloads the models to a generic ephemeral volume mounted on `/tmp` instead of the node disk, for clusters that limit the node ephemeral storage of a pod, such as GKE Autopilot (10Gi). The pod also gets `fsGroup: 1000` unless `aiModels.sync.podSecurityContext` sets one.
* New `clickhouse.topologySpreadConstraints` and `clickhouse.keeper.topologySpreadConstraints` values, for example to spread the ClickHouse and Keeper replicas across zones. They are rendered as templates, so the label selector can use `{{ include "clickhouse.fullname" . }}`.
* New `values-gke-autopilot.yaml` for installing on GKE Autopilot, to pass before your own values file: it runs the processing jobs on an NVIDIA L4 GPU with the NVIDIA libraries on `LD_LIBRARY_PATH`, downloads the synced models to an ephemeral volume, uses `standard-rwo` for ClickHouse and Keeper and spreads them across zones, lets Alloy run on GPU and compute-class nodes, and removes the pod anti-affinity of Loki and its gateway. See the GKE Autopilot section of the README.
* `bootstrap-gcp` 0.4.0 ships its own `values-gke-autopilot.yaml`, and has new values: `nvidiaDriverInstaller.enabled` (default `true`) for the COS NVIDIA driver installer DaemonSet, and `secrets-store-csi-driver-provider-gcp.enabled` (default `true`) for the GCP provider of the Secrets Store CSI driver.

### Fixes
* `frontend.podAnnotations` rendered at the wrong indentation, which produced invalid frontend Deployments.
* Setting `clickhouse.keeper.affinity` or `clickhouse.keeper.tolerations` made the chart fail to render (`YAML parse error on templates/ch_keeper.yaml`). They are now applied to the Keeper pods.
* Setting `primaryProcessing.env`, `fullProcessing.env`, `ingestionWorker.env`, `monitoring.env` or `aiModels.sync.env` printed `cannot overwrite table with non table`, because their defaults were maps. The defaults are now empty lists. The rendered manifests do not change.
* The ClickHouse operator could start with its default credentials when its credentials secret did not exist yet, for example while External Secrets was still syncing it, and kept them until it was restarted. The secret is now `clickhouse-operator-credentials`, created by this chart with `altinity-clickhouse-operator.secret.username` and `password`, and the operator and its metrics exporter do not start until it exists. New `clickhouse.operatorCredentials.createSecret` value (default `true`): set it to false to create the secret yourself, with the keys `username` and `password`. The operator restarts once on upgrade, with the same credentials. If your values set `altinity-clickhouse-operator.secret.create: false` to provide your own secret, rename that secret to `clickhouse-operator-credentials` and set `clickhouse.operatorCredentials.createSecret: false`. If your values set `altinity-clickhouse-operator.operator.env` or `metrics.env`, add the `CHOP_CREDENTIALS_SECRET_READY` variable of the chart defaults to them.
* `bootstrap-gcp`: `cert-manager.enabled: false` was ignored and cert-manager was always installed. It is now honored. If your values set it to false, cert-manager is removed on upgrade: remove the setting to keep it.

### Changed defaults
* The processing jobs report to OpenTelemetry as `nebuly-ingestion-worker-jobs` (`OTEL_SERVICE_NAME`), the name their code already uses for traces and profiles, instead of `nebuly-ingestion-worker`. This applies to every CronJob and Job that runs the ingestion worker or inference image (process-all, the reprocessing and reset jobs, data retention, clean topics and monitoring) and to the full-processing Deployment. The ingestion worker Deployment keeps `nebuly-ingestion-worker`. Their metrics, and their logs in log collectors that read the variable, such as the Datadog agent, are no longer mixed with those of the ingestion worker.
* The backend has a startup probe (`/healthz`, every 10s, up to 6 minutes), so liveness checks only start once the backend is up. Before, a backend that took longer than about 75 seconds to start was restarted.
* The ingestion worker liveness probe has a 10s timeout instead of the 1s Kubernetes default. Its health check takes about half a second, and longer on a busy node, which caused restarts.
* Every container now requests CPU and memory, except the GPU processing containers, whose memory depends on the install. The values come from the usage of running installs. Clusters that size pods from their requests, such as GKE Autopilot, otherwise apply large defaults.
  * Lower memory requests for containers that had a memory limit but no request, where Kubernetes used the limit as the request: backend and its migrations init container `768Mi` (was `1024Mi`), backend scheduler `1Gi` (was `2Gi`), event ingestion `128Mi` (was `256Mi`), frontend `128Mi` (was `150Mi`), monitoring and the ClickHouse system log cleanup `256Mi` (was `512Mi`), and Keeper `512Mi` (was `4Gi`). The memory limits are unchanged.
  * New CPU requests: ClickHouse `1`, Keeper `100m`, models sync `250m`.
  * New requests for the containers that had no resources: Alloy, the `clickhouse-backup` sidecar and the backup CronJobs, the Kafka topic and user operators, the OpenTelemetry collector, the ClickHouse operator and its metrics exporter and CRD install Job, and the Loki rules sidecar and exporters. They have no limits.
  * The new requests are merged with the resources set in your values. If your values set a memory or CPU limit lower than one of the new default requests, for example `backend.resources.limits.memory: 512Mi`, also set the request to at most the limit. Otherwise Kubernetes rejects the pods.

### Deprecations
* `telemetry.promtail.enabled` and `telemetry.promtail.sendLogs` are deprecated but still honored when set: the collector is disabled if either `telemetry.promtail.enabled` or `telemetry.alloy.enabled` is false, and logs are sent to Nebuly if either `sendLogs` is true. Move them to `telemetry.alloy.*`. `telemetry.promtail.image` is no longer used: set `telemetry.alloy.image` instead.

### Breaking changes
These apply only if `loki.enabled` is true (the default).
* The `loki.minio` values were removed, together with MinIO. The Loki chart rejects unknown keys, so an upgrade fails with `additional properties 'minio' not allowed` until you remove any `loki.minio` (and `loki.bloomCompactor`) settings from your values.
* Logs that Loki already moved to MinIO are not readable after the upgrade. Loki keeps logs for 15 days, so this only affects older entries in the admin log export. Logs not yet moved (still in the Loki write-ahead log) are kept.
* `loki.deploymentMode` is now `Monolithic`, the new name of `SingleBinary`. With filesystem storage `loki.singleBinary.replicas` must stay 1. For more replicas, configure object storage first.
* For a custom `loki.singleBinary.persistence.size`, see the `statefulSetRecreateJob` notes in the Loki chart: the size of an existing volume cannot change in place.
* On clusters without a default StorageClass, set `loki.singleBinary.persistence.storageClass` (for example `gp3-csi` on EKS). Otherwise the Loki volume stays `Pending` with `no persistent volumes available for this claim and no storage class is set`. If that already happened, delete the `<release>-loki` StatefulSet and its `storage-<release>-loki-0` claim before upgrading again with the StorageClass set: the volume template of an existing StatefulSet cannot change in place.

Upgrade steps:
1. Remove `loki.minio` and `loki.bloomCompactor` from your values, if present.
2. Upgrade the chart.
3. Delete the leftover MinIO volumes: `kubectl delete pvc -n <namespace> export-0-<release>-minio-0 export-1-<release>-minio-0`.

The upgrade also rolls out the backend and ingestion worker Deployments because of the probe changes, the log collector, as Alloy replaces Promtail, and every workload whose resource requests changed. With all components enabled, the platform reserves about the same memory as before (about 1.4Gi less for the backend, scheduler, event ingestion and frontends, 1.4Gi more for the containers that had no requests, and 3.5Gi less for each Keeper replica), plus 128Mi on each node for Alloy, and about 1.3 more CPU, mostly for ClickHouse. It restarts the ClickHouse pods once, one replica at a time, because the operator adds the password env vars to them. The passwords keep the values they have today, so they need no upgrade step. After changing a password in the secret, restart ClickHouse and the workloads that read it for the new value to apply.

## v1.113.0

### Fixes
* Values validation now checks allowed values exactly. Before, partial or empty values passed (for example `aiModels.registry: azure` or `kafka.saslMechanism: SHA`). Affects `aiModels.registry`, `kafka.saslMechanism`, `backend.settings.multiTenancyMode`, `interactionsAccessControl.openDetailsMode` and `clickhouse.backups.remoteStorage`.
* `auth.loginModes` is now parsed as a comma-separated list: unknown modes are rejected, and at least one mode is required.
* ClickHouse backups to `gcp_bucket` now require `clickhouse.backups.gcp.bucketName`, and to `azure_storage` require `storageAccountName`, `storageContainerName` and `storageAccountKey` (or `existingSecret.name`). Before, only `aws_s3` settings were checked.
* `strimzi.enabled` must be false when `kafka.external` is true, since the Strimzi operator is only used by the chart-managed Kafka cluster.
* Only one of `bootstrap-aws`, `bootstrap-azure`, `bootstrap-gcp` can be enabled.
* URL values (`frontend.backendApiUrl`, `frontend.authApiUrl`, `openAi.endpoint`) now accept hosts without a dot, such as in-cluster service names. `frontend.rootUrl` is validated when set.

### Breaking changes
* `aiModels.registry` is now required. Installs that left it empty will fail validation on upgrade: set it to one of `aws_s3`, `azure_ml`, `azure_storage`, `gcp_bucket`.
* Installs whose values contain one of the invalid values or combinations above will fail validation on upgrade until fixed.

## v1.92.13

### Features
* Mount a memory-backed `/dev/shm` volume (default `1Gi`) on the full-processing deployment and the primary processing CronJobs. Configurable via `fullProcessing.shmSize` and `primaryProcessing.shmSize`.
* Optionally raise the open-file-descriptor soft limit (`ulimit -n`) for the full-processing deployment and the primary processing CronJobs. Configurable via `fullProcessing.nofileLimit` and `primaryProcessing.nofileLimit`. Empty by default, which leaves the container command unchanged.

## v1.83.0

### Features
* Bump Worker to 1.66

## v1.79.0

### Features
* Kafka now uses KRaft as consesus algorithm and deprecates Zookeeper

### Breaking changes
* If using Kafka through Strimzi operator:
  - The upgrade to this version **MUST** be done from v1.78.0
  - First set in the values.yaml **kafka.kraft=disabled**, then **kafka.kraft=migration**
  - and finally, after it is finished, remove it so it will default to **enabled**
  
## v1.78.1

### Fixes
* Fix to broken SQL query in the backend

## v1.80.0

### Features
* Removed Zookeeper from Kafka

## v1.79.0

### Features
* Kafka now uses KRaft as consesus algorithm and deprecates Zookeeper

### Breaking changes
* If using Kafka through Strimzi operator:
  - The upgrade to this version **MUST** be done from v1.78.0
  - First set in the values.yaml **kafka.kraft=disabled**, then **kafka.kraft=migration**
  - and finally, after it is finished, remove it so it will default to **enabled**
## v1.78.0

### Features
* Strimzi Kafka Operator now uses NodePools CR to manage brokers

## v1.17.0

### Features
* New LLMs
* Improved telemetry authentication

### Breaking changes
* A new API Key is required for the telemetry.

## v1.15.0

### Breaking changes
* Rename value `openai.frustrationDetectionDeployment` to `openai.gpt4oDeployment`
* Rename value `actionsProcessing` to `primaryProcessing`
* Merge values `ingestionWorker.topicsClustering`
  and `ingestionWorker.suggestionsGeneration` into
  `secondaryProcessing`
* New `reprocessing` format:
  ```yaml
    reprocessing:
        modelSuggestions:
            enabled: false
        topicsAndActions:
            enabled: false
    ```
