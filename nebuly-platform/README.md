# Nebuly Platform

![Version: 1.116.0](https://img.shields.io/badge/Version-1.116.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 1.0.0](https://img.shields.io/badge/AppVersion-1.0.0-informational?style=flat-square)

Helm chart for installing Nebuly's Platform on Kubernetes.

**Homepage:** <https://nebuly.com>

## Installation

1. Create a namespace for the deployment.

```bash
kubectl create namespace nebuly
```

2. Create an image pull secret to access the Nebuly Platform Docker images, using
the `dockerfile.json` provided by Nebuly.

```bash
kubectl create secret docker-registry \
    nebuly-docker-pull \
    --from-file=.dockerconfigjson=dockerfile.json \
    --namespace nebuly
```

3. Create the secret that contains the telemetry credentials provided by Nebuly, and the secret containing the remote access token.

```bash
kubectl create secret generic nebuly-telemetry \
  --from-literal=telemetry-tenant=<tenant> \
  --from-literal=telemetry-api-key=<api-key> \
  --namespace nebuly
```

```bash
kubectl create secret generic nebuly-remote-access \
  --from-literal=api-token=<api-token> \
  --namespace nebuly
```

4. Include the created secret in the `imagePullSecrets` field of the `values.yaml` file.

```yaml
imagePullSecrets:
  - name: nebuly-docker-pull
```

5. Install the chart
You can install the chart with the following command:

```bash
helm install oci://ghcr.io/nebuly-ai/helm-charts/nebuly-platform \
  --namespace nebuly \
  --generate-name \
  -f values.yaml
```

## GKE Autopilot

To install the chart on GKE Autopilot 1.30.2-gke.1394000 or later, use the values in
[`values-gke-autopilot.yaml`](./values-gke-autopilot.yaml), passed before your own values file.
The file is also in the chart package: `helm pull oci://ghcr.io/nebuly-ai/helm-charts/nebuly-platform --untar`.

```bash
helm install nebuly oci://ghcr.io/nebuly-ai/helm-charts/nebuly-platform \
  --namespace nebuly \
  -f values-gke-autopilot.yaml \
  -f values.yaml
```

The file:

* runs the processing jobs on one NVIDIA L4 GPU, selected with `cloud.google.com/gke-accelerator`, and puts the
  NVIDIA libraries that Autopilot mounts on `LD_LIBRARY_PATH`;
* downloads the models of the sync Job to a generic ephemeral volume, since Autopilot limits the ephemeral storage
  of general-purpose pods to 10Gi;
* uses the `standard-rwo` StorageClass for ClickHouse and Keeper, and spreads them across zones;
* lets Alloy run on GPU and compute-class nodes, with a namespaced Role;
* removes the pod anti-affinity of Loki and its gateway, which Autopilot rejects below 500m CPU.

On Autopilot:

* Install `bootstrap-gcp` as its own release with its [`values-gke-autopilot.yaml`](../bootstrap-gcp/values-gke-autopilot.yaml),
  and keep `bootstrap-gcp.enabled` false here. Autopilot rejects the privileged DaemonSets of the GPU operator and the
  Secrets Store CSI driver, and installs the GPU drivers itself.
* To mount secrets from Secret Manager, enable the [Secret Manager add-on](https://docs.cloud.google.com/secret-manager/docs/secret-manager-managed-csi-component).
  Use `provider: gke` in your `SecretProviderClass`, and the `secrets-store-gke.csi.k8s.io` driver in the CSI volumes of
  your values instead of `secrets-store.csi.k8s.io`.
* For more GPUs, raise `nvidia.com/gpu` in both `primaryProcessing.resources.requests` and `limits`, and the memory
  with them.
* To select a GKE `ComputeClass` instead of the accelerator, for example to fall back to Spot capacity, create the
  ComputeClass before installing the chart and replace the `nodeSelector`. Helm applies unknown kinds after the
  workloads, so a ComputeClass in `extraObjects` does not exist yet when the CronJob is created on a first install.

## Exposing the services to the Internet

To expose the Platform services to the Internet, you need to specify the Ingress configurations of each
service in the `values.yaml` file. You can expose the following services:

* `frontend`: the Platform frontend application
* `authService`: endpoints used for authentication and authorization
* `backend`: the Platform backend APIs used by the frontend
* `eventIngestion`: the Platform event ingestion APIs, used for receiving events and interactions.

The chart does not depend on a specific Ingress controller. Set `className` and any controller-specific
annotations on each service's `ingress` block to match your cluster (for example `gce` on GKE, or any
other IngressClass installed in the cluster). [cert-manager](https://github.com/cert-manager/cert-manager)
can be used for TLS; if you enable the bundled `clusterIssuer`, set `clusterIssuer.ingressClass` to the
same IngressClass.

The configuration below exposes the services using the following domains:
* `platform.example.nebuly.com`: the frontend application
* `backend.example.nebuly.com`: the backend APIs
* `backend.example.nebuly.com/auth`: the authentication and authorization endpoints
* `backend.example.nebuly.com/event-ingestion`: the event ingestion APIs

<details>
<summary> <b> Example values for ingress configuration </b> </summary>

```yaml
clusterIssuer:
  enabled: true
  name: letsencrypt
  email: support@example.com
  ingressClass: gce

backend:
  ingress:
    enabled: true
    className: gce
    annotations:
        cert-manager.io/cluster-issuer: letsencrypt
    tls:
      - hosts:
          - backend.example.nebuly.com
        secretName: tls-secret-backend
    hosts:
      - host: backend.example.nebuly.com
        paths:
          - path: /api
            pathType: Prefix

frontend:
  backendApiUrl: https://backend.example.nebuly.com
  rootUrl: https://platform.example.nebuly.com
  authApiUrl: https://backend.example.nebuly.com/auth

  ingress:
    enabled: true
    className: gce
    annotations:
        cert-manager.io/cluster-issuer: letsencrypt
    tls:
      - hosts:
          - platform.example.nebuly.com
        secretName: tls-secret-frontend
    hosts:
      - host: platform.example.nebuly.com
        paths:
          - path: /
            pathType: Prefix

eventIngestion:
  ingress:
    enabled: true
    className: gce
    annotations:
        cert-manager.io/cluster-issuer: letsencrypt
    tls:
      - hosts:
          - backend.example.nebuly.com
        secretName: tls-secret-backend
    hosts:
      - host: backend.example.nebuly.com
        paths:
          - path: /event-ingestion
            pathType: Prefix

authService:
  ingress:
    enabled: true
    className: gce
    annotations:
        cert-manager.io/cluster-issuer: letsencrypt
    tls:
      - hosts:
          - backend.example.nebuly.com
        secretName: tls-secret-backend
    hosts:
      - host: backend.example.nebuly.com
        paths:
          - path: /auth
            pathType: Prefix
```
</details>

## Network policies

Set `networkPolicy.enabled: true` to create Kubernetes NetworkPolicies that only let the
platform pods receive traffic on the paths below. Your cluster needs a CNI that enforces
NetworkPolicies, for example Calico, Cilium or Azure Network Policy Manager. Outgoing traffic
is restricted only with `networkPolicy.egress.enabled` (see [Outgoing traffic](#outgoing-traffic)).

| Pods | Accept traffic from |
|------|---------------------|
| Backend | The ingress controller, ingestion worker, processing jobs, full processing, MCP server, Slack bot, monitoring job and remote access. |
| Auth service | The ingress controller, backend, scheduler, event ingestion, ingestion worker, processing jobs, full processing, MCP server, Slack bot and remote access. |
| Frontend | The ingress controller and remote access. |
| Frontend v2, event ingestion, MCP server, Slack bot | The ingress controller. |
| Remote access | The backend. |
| Backend scheduler, ingestion worker, full processing, Alloy, all job pods | Nothing. |
| Redis | The backend and the backend scheduler. |
| ClickHouse | The backend, scheduler, cleanup job, upgrade migrations and remote access (ports 8123 and 9000), the backup jobs (also 7171), the ClickHouse operator and the other ClickHouse replicas. |
| ClickHouse Keeper | ClickHouse and the operator (port 2181), and the other Keeper replicas. |
| Kafka (in-cluster) | Event ingestion, ingestion worker, processing jobs, full processing and monitoring job, through the Strimzi `networkPolicyPeers` of the listener. Strimzi creates the policies. |

Every other pod of the release is selected by a default-deny policy. Pods of other releases
and other workloads in the namespace are not affected. The OpenTelemetry collector and Loki are
not covered: use `collector.networkPolicy` and `loki.networkPolicy`.

Configure `networkPolicy.ingressController` before enabling policies if you use Ingress.
The controller reaches a component only when a chart Ingress routes to it. Empty selectors grant
no controller access. A pod selector alone matches only the release namespace. With MCP enabled,
the frontend Ingress also routes OAuth discovery requests to auth and MCP. NetworkPolicies allow
the controller to reach their HTTP ports, not individual paths.

Example for Envoy and ingress-nginx in the same namespace, with Prometheus scraping and a VPN:

```yaml
networkPolicy:
  enabled: true
  ingressController:
    namespaceSelector:
      matchLabels:
        kubernetes.io/metadata.name: ingress-nginx
    podSelector:
      matchExpressions:
        - key: app.kubernetes.io/name
          operator: In
          values: [envoy, ingress-nginx]
  monitoring:
    enabled: true
    namespaceSelector:
      matchLabels:
        kubernetes.io/metadata.name: prometheus
    podSelector:
      matchLabels:
        app.kubernetes.io/name: prometheus
  trustedPeers:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: vpn
      podSelector:
        matchLabels:
          app.kubernetes.io/name: vpn-router
```

`networkPolicy.trustedPeers` can reach every port of the platform pods, Redis, ClickHouse and
Kafka included. Use it only for sources you trust with that access, for example the VPN of your
administrators. A VPN that keeps the client addresses needs an `ipBlock` peer instead.

Use `networkPolicy.extraIngress.<component>` for other callers, for example applications that
send events to the event ingestion from inside the cluster, and `networkPolicy.kafkaPeers` for
other Kafka clients.

Some network policy engines, such as Azure Network Policy Manager, have no audit mode: a policy
blocks traffic as soon as it is applied. Check the traffic of your installation (for example
callers you added outside the chart) before turning the policies on. Health probes come from the
kubelet on the node, which Calico and Azure Network Policy Manager always allow. With some
Cilium setups you may need to allow the host explicitly.

### Outgoing traffic

With `networkPolicy.egress.enabled: true` as well, the platform pods can only connect to DNS
(port 53), to the components that accept them in the table above, to the OpenTelemetry collector
and Loki when they use them, and to the external destinations you configure.

NetworkPolicies cannot match host names, so the chart cannot derive the rules for your databases,
model provider, storage and telemetry. `networkPolicy.egress.external` holds them, and is added to
every component except Redis, ClickHouse Keeper, the ClickHouse backup jobs and the MCP server
(unless its Sentry is on), which need nothing outside the release.

`external` is empty by default, and the chart fails to render when egress is enabled without it or
`networkPolicy.egress.externalByComponent`, which replaces it for the components that need
different destinations:

```yaml
networkPolicy:
  enabled: true
  egress:
    enabled: true
    external:
      # PostgreSQL
      - to:
          - ipBlock:
              cidr: 10.0.10.4/32
        ports:
          - protocol: TCP
            port: 5432
      # Public HTTPS services, without the private and link-local ranges
      - to:
          - ipBlock:
              cidr: 0.0.0.0/0
              except: [10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.0.0/16]
        ports:
          - protocol: TCP
            port: 443
    externalByComponent:
      frontend: []
```

Also allow, where you use them:

- the Kubernetes API server, for the backend, Alloy, the models sync and the upgrade hooks (`preUpgrade`)
- the instance metadata endpoint of your cloud (`169.254.169.254`), if the pods get their credentials from it
- an external Kafka, usually on port 9092 or 9093
- PostgreSQL and the backup storage, for ClickHouse

With engines that match pod addresses with IP ranges, such as Calico, a range that contains the pod
network also allows the other pods of the cluster.

The models sync and the upgrade hooks run before an upgrade applies its policies, so they use the
destinations of the previous release. If they need a new one, for example another model registry,
allow it in an upgrade of its own first.

## Upgrades

Each new version can migrate the databases. The workloads that use them, the backend scheduler
and the processing, must not run while the migrations run. With `preUpgrade.enabled` (the
default), the chart stops them for the migrations and starts them again afterwards. How it works
depends on the tool that applies the chart.

With `preUpgrade.enabled: false`, the migrations run in the `migrations` init containers of the
ingestion worker and backend pods while the rest of the platform keeps running. Use it only if
you stop the backend scheduler and the processing yourself, or if you apply the chart with
`helm template` and `kubectl apply`, which would run the hook Job as a plain Job.

### Helm and Flux

When an upgrade changes the ingestion worker or backend image, the chart adds `pre-upgrade`
hooks that run before the new version is applied:

1. `<release-name>-stop-workloads` deletes the backend scheduler, the ingestion worker and the
   processing: the full-processing Deployment, or the process-all CronJob. It then kills every
   processing run in progress: process-all, reprocess and reset Jobs, including those started by
   hand with `kubectl create job --from=cronjob/...` or from the platform. It waits until their
   pods are gone. Finished runs are kept.
2. `<release-name>-worker-migrations` runs the ingestion worker migrations.
3. `<release-name>-backend-migrations` runs the backend migrations, some of which read the
   ingestion worker tables.

The upgrade then creates the stopped workloads again, with the new version. Killed reprocess and
reset runs are not started again: start them again after the upgrade. Events keep being
collected while the ingestion worker is stopped, and are processed once it is back.

The chart compares the images with the running ones, so upgrades that do not change them do not
stop anything. To run the hooks on every upgrade, set `preUpgrade.onlyWhenImagesChange: false`.

The models sync (`aiModels.sync`) does not delay the upgrade: a `pre-upgrade` hook starts it
before the other hooks, without waiting for it, so it downloads the new model versions while the
migrations run. The processing pods wait for the models: their `pre-start-models` init container
fails, and restarts, until the sync is done. The upgrade, with `--wait`, waits for them up to its
timeout.

Helm waits for each hook up to the upgrade timeout, and the migrations can take several minutes
on large databases. Pass a `--timeout` long enough for them:

```bash
helm upgrade <release-name> oci://ghcr.io/nebuly-ai/helm-charts/nebuly-platform \
  -n <namespace> -f values.yaml --timeout 60m
```

With Flux, set `spec.timeout` (or `spec.upgrade.timeout`) in the `HelmRelease`: the Flux default
is 5 minutes.

```yaml
apiVersion: helm.toolkit.fluxcd.io/v2
kind: HelmRelease
spec:
  timeout: 60m
  values:
    preUpgrade:
      enabled: true
```

If a migration fails, the upgrade fails and the stopped workloads stay stopped, so that nothing
runs on a partly migrated database. Check the logs of the failed Job, fix the cause and run the
upgrade again: the migrations continue from where they stopped. Do not roll back: the previous
version may not work with the migrated databases. So do not pass `--atomic`
(`--rollback-on-failure` in Helm 4), and with Flux keep `spec.upgrade.remediation.retries` at
`0`, the default.

### ArgoCD

ArgoCD renders the chart with `helm template`, so the chart cannot compare the images with the
running ones. Instead, every sync:

1. Runs `<release-name>-stop-workloads` as a `Sync` hook in wave 0. It deletes the backend
   scheduler and the processing (the full-processing Deployment, or the process-all CronJob),
   kills every processing run in progress (process-all, reprocess and reset Jobs), and waits
   until their pods are gone. Killed reprocess and reset runs are not started again: start them
   again after the sync.
2. Applies the ingestion worker in wave 1. When its image changes, its old pods stop first and
   the `migrations` init container of the new pod runs the migrations.
3. Applies the full-processing Deployment in wave 2 and the backend in wave 3, whose `migrations`
   init container runs the backend migrations.
4. Applies the backend scheduler and the process-all CronJob in wave 4.

ArgoCD waits for each wave to be ready before the next one, so the scheduler and the processing
only start once the migrations are done. Every sync restarts them, even when the images do not
change.

With `aiModels.sync.enabled`, a `PreSync` hook first starts the models sync, without waiting for
it, so it downloads the new model versions while the waves are applied. The full-processing pods
wait for the models, so wave 2 can wait for the sync. Every sync starts the models sync again,
and replaces one still running.

## Uninstalling the Chart

To uninstall/delete the `my-release` deployment:

```bash
helm uninstall my-release
```

The command removes all the Kubernetes components associated with the chart and deletes the release.

The resources of the pre-upgrade hook and of the models sync hooks are not part of the release and
can stay, including the `<release>-models-sync-credentials` Secret. Remove them with:

```bash
kubectl -n <namespace> delete serviceaccount,role,rolebinding,job,cronjob,secret \
  -l 'app.kubernetes.io/instance=my-release,app.kubernetes.io/component in (nebuly-pre-upgrade,models-sync)'
```

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| aiModels | object | `{"aws":{"bucketName":"","endpointUrl":"","existingSecret":{"accessKeyIdKey":"","name":"","secretAccessKeyKey":""}},"azure":{"managedIdentityClientId":"","storageAccountName":"","storageContainerName":"","tenantId":""},"azureml":{"clientId":"","clientSecret":"","existingSecret":{"clientIdKey":"","clientSecretKey":"","name":""},"resourceGroup":"","subscriptionId":"","tenantId":"","workspace":""},"gcp":{"bucketName":"","projectName":""},"modelClassifier":{"name":"decision-classifier","version":"1"},"modelEmbedding":{"name":"embedding","version":"2"},"modelEnrichSegmentation":{"name":"enrich-segmentation","version":"2"},"modelInferenceInteractions":{"name":"interaction-analyzer-7b-v2","version":"47"},"modelPiiRemoval":{"name":"pii-removal","version":"14"},"modelSegmentation":{"name":"segmentation","version":"1"},"modelTierAssignment":{"name":"tier-assignor","version":"1"},"registry":"","sync":{"affinity":{},"enabled":false,"env":[],"ephemeralVolume":{"enabled":false,"size":"128Gi","storageClassName":""},"image":{"pullPolicy":"IfNotPresent","repository":"ghcr.io/nebuly-ai/nebuly-models-sync","tag":"v0.4.3"},"nodeSelector":{},"podAnnotations":{},"podLabels":{},"podSecurityContext":{"runAsNonRoot":true},"resources":{"limits":{"memory":"18Gi"},"requests":{"cpu":"250m","memory":"4Gi"}},"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"runAsNonRoot":true},"source":{"clientId":"","clientSecret":"","existingSecret":{"clientIdKey":"","clientSecretKey":"","name":""}},"tolerations":[],"volumeMounts":[],"volumes":[]}}` | Settings of the AI models used for inference. |
| aiModels.aws | object | - | Config of the AWS S3 model registry. |
| aiModels.aws.bucketName | string | `""` | The name of the AWS S3 bucket. |
| aiModels.aws.endpointUrl | string | `""` | Optional AWS S3 endpoint URL. The URL should not include the bucket name. Example: "https://my-domain.com:9444" |
| aiModels.aws.existingSecret | object | `{"accessKeyIdKey":"","name":"","secretAccessKeyKey":""}` | Optionally use an existing secret for AWS S3 authentication. If no secret is provided, the services will default to using the Service Account linked to an IAM Role with the required permissions. |
| aiModels.aws.existingSecret.accessKeyIdKey | string | `""` | The key of the secret containing the AWS Access Key ID. |
| aiModels.aws.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| aiModels.aws.existingSecret.secretAccessKeyKey | string | `""` | The key of the secret containing the AWS Secret Access Key. |
| aiModels.azure | object | - | Config of the Azure Storage model registry. |
| aiModels.azure.managedIdentityClientId | string | `""` | The client ID of the Azure managed identity used to access the Azure Storage account. |
| aiModels.azure.storageAccountName | string | `""` | The name of the Azure Storage account. |
| aiModels.azure.storageContainerName | string | `""` | The name of the Azure Storage container. |
| aiModels.azure.tenantId | string | `""` | The tenant ID of the Azure account. |
| aiModels.azureml | object | - | Config of the Azure Machine Learning model registry. |
| aiModels.azureml.clientId | string | `""` | The client ID of the Azure AD application used to access the Azure Machine Learning Workspace. |
| aiModels.azureml.clientSecret | string | `""` | The client secret of the Azure AD application used to access the Azure Machine Learning Workspace. |
| aiModels.azureml.existingSecret | object | - | Use an existing secret for the AzureML authentication. |
| aiModels.azureml.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| aiModels.azureml.resourceGroup | string | `""` | The name of the Azure resource group containing the Azure Machine Learning Workspace. |
| aiModels.azureml.subscriptionId | string | `""` | The subscription ID of the Azure Machine Learning Workspace. |
| aiModels.azureml.tenantId | string | `""` | The ID of the Azure Tenant where the Azure Machine Learning Workspace is located. To be provided only when not using an existing secret (see azureml.existingSecret value below). |
| aiModels.azureml.workspace | string | `""` | The name of the Azure Machine Learning Workspace. |
| aiModels.gcp | object | - | Config of the GCP Storage model registry. |
| aiModels.gcp.bucketName | string | `""` | The name of the GCP bucket. |
| aiModels.gcp.projectName | string | `""` | The name of the GCP project containing the bucket. |
| aiModels.registry | string | `""` | The kind of registry used to store the AI models. Available values are: "azure_ml", "aws_s3", "azure_storage", "gcp_bucket" |
| aiModels.sync | object | - | Settings for the Sync Job that pulls AI models from Nebuly's private registry and makes them available in your platform's registry. The Job checks if the specified model versions are available in your private registry. If not, it pulls them from Nebuly's registry and pushes them to your registry. At the start of each install and upgrade, a hook starts the Job from the `<release>-models-sync` CronJob (a hook too, suspended, never scheduled) without waiting for it, so it runs while the migrations do and its time does not add to the upgrade. Check it with `kubectl get job <release>-models-sync`. |
| aiModels.sync.enabled | bool | `false` | Enable or disable the Sync Job. Default is false for compatibility reasons. |
| aiModels.sync.env | list | `[]` | Additional environment variables, in the standard Kubernetes format. Example: - name: MY_ENV_VAR   value: "my-value" |
| aiModels.sync.ephemeralVolume | object | - | Store the downloaded models on a generic ephemeral volume mounted on `/tmp`, instead of the node disk. Use it where the node ephemeral storage of a pod is limited, such as GKE Autopilot (10Gi). The volume is deleted with the pod. |
| aiModels.sync.ephemeralVolume.enabled | bool | `false` | If True, mount the ephemeral volume. The pod also gets `fsGroup: 1000`, unless `podSecurityContext` sets one. |
| aiModels.sync.ephemeralVolume.size | string | `"128Gi"` | Size of the volume. It must hold the largest model. |
| aiModels.sync.ephemeralVolume.storageClassName | string | `""` | Storage class of the volume. Empty uses the cluster default. |
| aiModels.sync.resources | object | `{"limits":{"memory":"18Gi"},"requests":{"cpu":"250m","memory":"4Gi"}}` | Resources of the models sync container. |
| aiModels.sync.source | object | `{"clientId":"","clientSecret":"","existingSecret":{"clientIdKey":"","clientSecretKey":"","name":""}}` | Source Nebuly models registry. |
| aiModels.sync.source.existingSecret | object | - | Use an existing secret for the AzureML authentication. |
| aiModels.sync.source.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| aiModels.sync.volumeMounts | list | `[]` | Additional volumeMounts |
| aiModels.sync.volumes | list | `[]` | Additional volumes |
| altinity-clickhouse-operator | object | - | Settings of the Altinity ClickHouse operator subchart, deployed when `clickhouse.enabled` is true. See the [chart values](https://github.com/Altinity/clickhouse-operator/tree/master/deploy/helm/clickhouse-operator). |
| analyticDatabase.existingSecret | object | - | Use an existing secret for the database authentication. |
| analyticDatabase.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| analyticDatabase.name | string | `"analytics"` | The name of the database used to store analytic data (interactions, actions, etc.). To be provided only when not using an existing secret (see analyticDatabase.existingSecret value below). |
| analyticDatabase.password | string | `""` | The password for the database user. To be provided only when not using an existing secret (see analyticDatabase.existingSecret value below). |
| analyticDatabase.schema | string | `"public"` | The schema of the database used to store analytic data. |
| analyticDatabase.server | string | `""` | The host of the database used to store analytic data. |
| analyticDatabase.user | string | `""` | The user for connecting to the database. |
| annotations | object | `{}` | Extra annotations that will be added to all resources. |
| auth.addMembersEnabled | bool | `true` | If True, enable the admin panel for inviting new members to the platform. |
| auth.adminUserEnabled | bool | `false` | If true, an initial admin user with username/password login will be created. |
| auth.adminUserPassword | string | `"admin"` | The password of the initial admin user. To be provided only when not using an existing secret (see auth.existingSecret.adminUserPasswordKey value below). |
| auth.adminUserUsername | string | `"admin@nebuly.ai"` | The username of the initial admin user. |
| auth.affinity | object | `{}` |  |
| auth.corsAllowOrigins | list | `[]` | If provided, add a CORS middleware to the auth service with the specified origins.  If empty, the CORS middleware will be disabled, and it will be assumed that CORS headers and settings are managed by the Ingress controller. |
| auth.enableAuditLogging | bool | `false` | If true, enable audit logging. |
| auth.existingSecret | object | - | Use an existing secret for the database authentication. |
| auth.existingSecret.adminUserPasswordKey | string | `""` | Key of the existing secret holding the password of the initial admin user. If empty, the password is read from the secret created by the chart (auth.adminUserPassword). |
| auth.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| auth.fullnameOverride | string | `""` |  |
| auth.google | object | `{"clientId":"","clientSecret":"","enabled":false,"existingSecret":{"clientIdKey":"","clientSecretKey":"","name":""},"redirectUri":"","roleMapping":""}` | Google authentication configuration. Used when `auth.loginModes` contains "google". |
| auth.google.clientId | string | `""` | The Client ID of the Google application. To be provided only when not using an existing secret (see google.existingSecret value below). |
| auth.google.clientSecret | string | `""` | The Client Secret of the Google application. To be provided only when not using an existing secret (see google.existingSecret value below). |
| auth.google.existingSecret | object | - | Use an existing secret for Google SSO authentication. |
| auth.google.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| auth.google.redirectUri | string | `""` | The callback URI of the SSO flow. Must be the same as the redirect URI configured for the Okta application. Must be in the following format: "https://<backend-domain>/auth/oauth/google/callback" Where <backend-domain> is the domain defined in `backend.ingress`. |
| auth.google.roleMapping | string | `""` | The mapping between Nebuly roles and Google groups. Example: "viewer:<viewer-group-email>,admin: <admin-group-email>,member: <member-group-email>" |
| auth.image.pullPolicy | string | `"IfNotPresent"` |  |
| auth.image.repository | string | `"ghcr.io/nebuly-ai/nebuly-tenant-registry"` |  |
| auth.image.tag | string | `"v1.32.0"` |  |
| auth.ingress | object | - | Ingress configuration for the login endpoints. |
| auth.jwtSigningKey | string | `""` | Private RSA Key used for signing JWT tokens. Required only if not using an existing secret (see auth.existingSecret value below). |
| auth.ldap | object | `{"activeDirectoryRoot":"","adminPassword":"","adminUsername":"","attributeMapping":"","enabled":false,"existingSecret":{"adminPasswordKey":"","adminUsernameKey":"","name":""},"groupObjectClass":"","host":"","port":"389","roleMapping":"","searchBase":"","userSearchFilter":""}` | LDAP authentication configuration. |
| auth.ldap.activeDirectoryRoot | string | `""` | Optional directory root for the LDAP server. |
| auth.ldap.adminPassword | string | `""` | The password of the LDAP user with permissions to perform LDAP searches. To be provided only when not using an existing secret (see auth ldap.existingSecret value below). |
| auth.ldap.adminUsername | string | `""` | The username of the LDAP user with permissions to perform LDAP searches. To be provided only when not using an existing secret (see auth ldap.existingSecret value below). |
| auth.ldap.attributeMapping | string | `""` | Custom mapping for LDAP attributes used for users full name and email. If not provided, the following attributes will be used: * `mail`: user email * `cn`: user full name  When provided, it should be a comma separated list of attributes. Example: `email:<ldap-attribute>,full_name:<ldap-attribute>` |
| auth.ldap.enabled | bool | `false` | If true, enable LDAP authentication. |
| auth.ldap.groupObjectClass | string | `""` | The name of the object class used for groups. |
| auth.ldap.host | string | `""` | The address of LDAP server. |
| auth.ldap.port | string | `"389"` | The port of the LDAP server. |
| auth.ldap.roleMapping | string | `""` | Mapping between LDAP Roles and Nebuly roles. Example: `<ladp-admin>:admin, <ldap-member>:member, <ldap-viewer>:viewer`. |
| auth.ldap.searchBase | string | `""` | The LDAP search base to use. Example: `dc=example,dc=org` |
| auth.ldap.userSearchFilter | string | `""` | The search filter to use for user searches. Example: `(&(objectClass=inetOrgPerson))` |
| auth.loginModes | string | `"password"` | The available login modes. Value must be string with the login mode specified as a comma-separated list. Possible values are: `password`, `microsoft`, `okta`, `google`. |
| auth.microsoft | object | - | Microsoft Entra ID authentication configuration. Used when `auth.loginModes` contains "microsoft". |
| auth.microsoft.clientId | string | `""` | The Client ID (e.g. Application ID) of the Microsoft Entra ID application. To be provided only when not using an existing secret (see microsoft.existingSecret value below). |
| auth.microsoft.clientSecret | string | `""` | The Client Secret of the Microsoft Entra ID application. To be provided only when not using an existing secret (see microsoft.existingSecret value below). |
| auth.microsoft.enabled | bool | `false` | If true, enable Microsoft Entra ID SSO authentication. |
| auth.microsoft.existingSecret | object | - | Use an existing secret for Microsoft Entra ID authentication. |
| auth.microsoft.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| auth.microsoft.redirectUri | string | `""` | The callback URI of the SSO flow. Must be the same as the redirect URI configured for the Microsoft Entra ID application. Must be in the following format: "https://<backend-domain>/auth/oauth/microsoft/callback" Where <backend-domain> is the domain defined in `backend.ingress`. |
| auth.microsoft.roleMapping | string | `""` | Optional mapping between Nebuly roles and Microsoft Entra ID groups. If not provided, Nebuly roles will be read from the App Roles assigned to users in the Microsoft Entra ID application. Example: "viewer:<group-id>,admin:<group-id>,member:<group-id>" |
| auth.microsoft.tenantId | string | `""` | The ID of the Azure Tenant where the Microsoft Entra ID application is located. |
| auth.nodeSelector | object | `{}` |  |
| auth.okta | object | `{"clientId":"","clientSecret":"","enabled":false,"existingSecret":{"clientIdKey":"","clientSecretKey":"","name":""},"issuer":"","redirectUri":""}` | Okta authentication configuration. Used when `auth.loginModes` contains "okta". |
| auth.okta.clientId | string | `""` | The Client ID of the Okta application. To be provided only when not using an existing secret (see okta.existingSecret value below). |
| auth.okta.clientSecret | string | `""` | The Client Secret of the Okta application. To be provided only when not using an existing secret (see okta.existingSecret value below). |
| auth.okta.existingSecret | object | - | Use an existing secret for Okta SSO authentication. |
| auth.okta.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| auth.okta.issuer | string | `""` | The issuer of the Okta application. |
| auth.okta.redirectUri | string | `""` | The callback URI of the SSO flow. Must be the same as the redirect URI configured for the Okta application. Must be in the following format: "https://<backend-domain>/auth/oauth/okta/callback" Where <backend-domain> is the domain defined in `backend.ingress`. |
| auth.podAnnotations | object | `{}` |  |
| auth.podLabels | object | `{}` |  |
| auth.podSecurityContext.runAsNonRoot | bool | `true` |  |
| auth.postgresDatabase | string | `"auth-service"` | The name of the PostgreSQL database used to store user data. |
| auth.postgresPassword | string | `""` | The password for the database user. Required only if not using an existing secret (see auth.existingSecret value below). |
| auth.postgresSchema | string | `"public"` | The schema of the PostgreSQL database used to store user data. |
| auth.postgresServer | string | `""` | The host of the PostgreSQL database used to store user data. |
| auth.postgresUser | string | `""` | The user for connecting to the database. Required only if not using an existing secret (see auth.existingSecret value below). |
| auth.refreshTokenExpirationDays | int | `7` | Number of days before a refresh token expires due to inactivity. Determines how long a user can remain logged in without activity before being required to log in again. For example, a value of 1 means users must log in again after 24 hours of inactivity. |
| auth.replicaCount | int | `1` |  |
| auth.resources.limits.memory | string | `"256Mi"` |  |
| auth.resources.requests.cpu | string | `"50m"` |  |
| auth.resources.requests.memory | string | `"128Mi"` |  |
| auth.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| auth.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| auth.securityContext.runAsNonRoot | bool | `true` |  |
| auth.sentry | object | `{"dsn":"","enabled":false,"environment":"","profilesSampleRate":0,"tracesSampleRate":0}` | Settings of the Sentry integration. |
| auth.sentry.dsn | string | `""` | The DSN of the Sentry project |
| auth.sentry.enabled | bool | `false` | If true, enable the Sentry integration. |
| auth.sentry.environment | string | `""` | The name of the Sentry environment. |
| auth.service.port | int | `80` |  |
| auth.service.type | string | `"ClusterIP"` |  |
| auth.tolerations | list | `[]` |  |
| auth.volumeMounts | list | `[]` |  |
| auth.volumes | list | `[]` |  |
| backend.affinity | object | `{}` |  |
| backend.corsAllowOrigins | list | `[]` | If provided, add a CORS middleware to the auth service with the specified origins.  If empty, the CORS middleware will be disabled, and it will be assumed that CORS headers and settings are managed by the Ingress controller. |
| backend.fullnameOverride | string | `""` |  |
| backend.image.pullPolicy | string | `"IfNotPresent"` |  |
| backend.image.repository | string | `"ghcr.io/nebuly-ai/nebuly-backend"` |  |
| backend.image.tag | string | `"v1.138.5"` |  |
| backend.ingress.annotations | object | `{}` |  |
| backend.ingress.className | string | `""` |  |
| backend.ingress.enabled | bool | `false` |  |
| backend.ingress.hosts[0].host | string | `"chart-example.local"` |  |
| backend.ingress.hosts[0].paths[0].path | string | `"/"` |  |
| backend.ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| backend.ingress.tls | list | `[]` |  |
| backend.interactionsDetailsAccessControlRoles | list | `["viewer","member","admin"]` | If interactionsDetailsAccessControlEnabled is true, the roles that are not allowed to access the interactions details. |
| backend.livenessProbe | object | `{"httpGet":{"path":"/healthz","port":"http"},"initialDelaySeconds":30,"periodSeconds":15}` | Liveness probe of the backend. |
| backend.nodeSelector | object | `{}` |  |
| backend.openapiEnabled | bool | `false` | If true, the backend serves its OpenAPI schema and interactive docs. |
| backend.podAnnotations | object | `{}` |  |
| backend.podLabels | object | `{}` |  |
| backend.podSecurityContext.runAsNonRoot | bool | `true` |  |
| backend.processingJobsRbac.enabled | bool | `true` | If true, create a namespace Role and RoleBinding so the backend ServiceAccount can list, create, and delete Jobs, read CronJobs, and get, list, and delete Pods. When serviceAccount is already defined, that account is used. Otherwise the chart creates a dedicated account. The backend and scheduler use this account only when this is enabled. Does not grant update, patch, pods/exec, pods/log, cluster-scoped access, or permission to delete CronJobs. |
| backend.readinessProbe | object | `{"httpGet":{"path":"/readyz","port":"http"},"initialDelaySeconds":30,"periodSeconds":10}` | Readiness probe of the backend. |
| backend.replicaCount | int | `1` |  |
| backend.resources | object | `{"limits":{"memory":"1024Mi"},"requests":{"cpu":"50m","memory":"768Mi"}}` | Resources of the backend and of its `migrations` init container. |
| backend.rootPath | string | `""` | Optionally, the base path of the Backend API when running behind a reverse proxy with a path prefix. Example: "/backend-service" |
| backend.scheduler.livenessProbe.failureThreshold | int | `10` |  |
| backend.scheduler.livenessProbe.httpGet.path | string | `"/healthz"` |  |
| backend.scheduler.livenessProbe.httpGet.port | string | `"http"` |  |
| backend.scheduler.livenessProbe.initialDelaySeconds | int | `10` |  |
| backend.scheduler.livenessProbe.periodSeconds | int | `15` |  |
| backend.scheduler.readinessProbe.httpGet.path | string | `"/readyz"` |  |
| backend.scheduler.readinessProbe.httpGet.port | string | `"http"` |  |
| backend.scheduler.readinessProbe.initialDelaySeconds | int | `10` |  |
| backend.scheduler.readinessProbe.periodSeconds | int | `10` |  |
| backend.scheduler.replicaCount | int | `1` | Number of scheduler replicas. Must be 0 or 1. |
| backend.scheduler.resources | object | `{"limits":{"memory":"2048Mi"},"requests":{"cpu":"50m","memory":"1Gi"}}` | Resources of the backend scheduler. |
| backend.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| backend.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| backend.securityContext.runAsNonRoot | bool | `true` |  |
| backend.sentry | object | `{"dsn":"","enabled":false,"environment":"","profilesSampleRate":0,"tracesSampleRate":0}` | Settings of the Sentry integration. |
| backend.sentry.dsn | string | `""` | The DSN of the Sentry project |
| backend.sentry.enabled | bool | `false` | If true, enable the Sentry integration. |
| backend.sentry.environment | string | `""` | The name of the Sentry environment. |
| backend.service.port | int | `80` |  |
| backend.service.type | string | `"ClusterIP"` |  |
| backend.settings.alembicTable | string | `""` | The name of the alembic table used to store the status of the backend migrations. If not provided, the default `alembic_version` table will be used. |
| backend.settings.commonAlembicTable | string | `"alembic_version_common"` | The name of the alembic table used to store the status of the migrations of the `backend.settings.commonSchema` tables. It must differ from `backend.settings.alembicTable` and `ingestionWorker.settings.alembicTable`. |
| backend.settings.commonSchema | string | `""` | The schema of the backend tables shared by every tenant (their names start with `nb_`). If not provided, the schema of the analytic database (`analyticDatabase.schema`) is used, so the database user needs no permission to create schemas. The backend creates the schema if it does not exist. |
| backend.settings.enableAuditLogging | bool | `false` | If true, enable audit logging. |
| backend.settings.enableSegments | bool | `false` | If true, enable the segments feature. |
| backend.settings.enableUserAnonymization | bool | `false` | If true, enable the user anonymization feature. It masks user identifiers in the  database and API responses using the provided key. |
| backend.settings.interactionRepartitionCutoverEnabled | bool | `true` | ClickHouse only. If true, cut over reads and writes to the repartitioned ClickHouse interaction data. |
| backend.settings.interactionRepartitionDiskHeadroomFactor | float | `1.3` | ClickHouse only. Free-disk headroom required while repartitioning interaction data, as a multiple of the data size. |
| backend.settings.interactionRepartitionEnabled | bool | `true` | ClickHouse only. If true, repartition interaction data stored in ClickHouse. |
| backend.settings.langfuseTrustedHosts | list | `[]` | Hosts of self-hosted Langfuse instances that the Langfuse integration can use although they are on a private network or served over http, for example a Langfuse in the same cluster (`langfuse-web.langfuse.svc.cluster.local`). Exact host names, without scheme or port. They apply to every tenant. Not needed for a Langfuse served over https on a public host. |
| backend.settings.multiTenancyMode | string | `"dynamic_schema"` |  |
| backend.settings.realTenant | string | `""` | The tenant used for the platform's internal operations. |
| backend.settings.scriptProjectIds | list | `[]` | A list of project IDs for which the scripts execution is enabled. If empty, the feature will be disabled for all projects. |
| backend.settings.taxonomyRoleConfig | string | `"nebuly:admin"` | Minimum taxonomy role, formatted as `<tenant>:<role>;<tenant>:<role>`. The role is the lowest privilege allowed; more-privileged roles are also allowed. |
| backend.settings.userAnonymizationKey | string | `""` | The key used to anonymize user identifiers. It must be a 32-character hexadecimal string. |
| backend.startupProbe | object | `{"failureThreshold":36,"httpGet":{"path":"/healthz","port":"http"},"periodSeconds":10}` | Startup probe of the backend. Liveness and readiness checks only start once it succeeds, so a slow start (migrations, model loading) does not get the pod killed. The default allows up to 6 minutes. Set it to null to disable it. |
| backend.tolerations | list | `[]` |  |
| backend.volumeMounts | list | `[]` |  |
| backend.volumes | list | `[]` |  |
| bootstrap-aws | object | `{"enabled":false}` | If True, install the Chart `nebuly-ai/bootstrap-aws`, which installs all the dependencies required for installing nebuly-platform on an EKS cluster on AWS. |
| bootstrap-azure | object | `{"enabled":false}` | If True, install the Chart `nebuly-ai/bootstrap-azure`, which installs all the dependencies required for installing nebuly-platform on an AKS cluster on Microsoft Azure. |
| bootstrap-gcp | object | `{"enabled":false}` | If True, install the Chart `nebuly-ai/bootstrap-gcp`, which installs all the dependencies required for installing nebuly-platform on an GKE cluster on Google Cloud Platform. |
| clickhouse.active | bool | `true` | Flag to roll out clickhouse progressively on existing postgres installations (first deploy clickhouse, then enable it on backend) |
| clickhouse.affinity | object | `{}` |  |
| clickhouse.auth.backupsUser | object | `{"password":"nebuly","username":"backups"}` | Credentials of the user used to create backups. The password is to be provided only when not using an existing secret (see clickhouse.auth.existingSecret value below). |
| clickhouse.auth.existingSecret | object | - | Use an existing secret, in the namespace of the release, for the passwords of the ClickHouse users. The passwords are then never written in the values, in the manifests or in the ClickHouseInstallation. |
| clickhouse.auth.existingSecret.backupsUserPasswordKey | string | `""` | Key of the password of the backups user. Defaults to `backups-user-password`. |
| clickhouse.auth.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| clickhouse.auth.existingSecret.nebulyUserPasswordKey | string | `""` | Key of the password of the Nebuly user. Defaults to `nebuly-user-password`. |
| clickhouse.auth.nebulyUser | object | `{"password":"nebuly","username":"nebulyadmin"}` | Credentials of the user used by Nebuly to access the ClickHouse database. The password is to be provided only when not using an existing secret (see clickhouse.auth.existingSecret value below). |
| clickhouse.backups | object | `{"aws":{"bucketName":"","endpointUrl":"","existingSecret":{"accessKeyIdKey":"","name":"","secretAccessKeyKey":""},"region":""},"azure":{"existingSecret":{"name":"","storageAccountKeyKey":""},"storageAccountKey":"","storageAccountName":"","storageContainerName":""},"cronJob":{"concurrencyPolicy":"","failedJobsHistoryLimit":null,"successfulJobsHistoryLimit":null,"ttlSecondsAfterFinished":null},"enabled":false,"fullBackupWeekday":7,"gcp":{"bucketName":"","projectName":""},"image":{"pullPolicy":"IfNotPresent","repository":"altinity/clickhouse-backup","tag":"2.8.3"},"jobResources":{"requests":{"cpu":"10m","memory":"128Mi"}},"numToKeepLocal":4,"numToKeepRemote":120,"podAnnotations":{},"podLabels":{},"remoteStorage":"","resources":{"requests":{"cpu":"10m","memory":"128Mi"}},"restore":{"backupName":"","enabled":false},"schedule":"0 */4 * * *"}` | Backups configuration. |
| clickhouse.backups.aws | object | - | Config of the AWS Bucket used for storing backups remotely. |
| clickhouse.backups.aws.bucketName | string | `""` | The name of the AWS S3 bucket. |
| clickhouse.backups.aws.endpointUrl | string | `""` | the bucket name. Example: "https://my-domain.com:9444" |
| clickhouse.backups.aws.existingSecret | object | `{"accessKeyIdKey":"","name":"","secretAccessKeyKey":""}` | linked to an IAM Role with the required permissions. |
| clickhouse.backups.aws.existingSecret.accessKeyIdKey | string | `""` | The key of the secret containing the AWS Access Key ID. |
| clickhouse.backups.aws.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| clickhouse.backups.aws.existingSecret.secretAccessKeyKey | string | `""` | The key of the secret containing the AWS Secret Access Key. |
| clickhouse.backups.aws.region | string | `""` | The AWS region where the bucket is located. |
| clickhouse.backups.azure | object | - | Config of the Azure Storage used for storing backups remotely. |
| clickhouse.backups.azure.existingSecret | object | `{"name":"","storageAccountKeyKey":""}` | Use an existing secret for the Azure Storage authentication. |
| clickhouse.backups.azure.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| clickhouse.backups.azure.existingSecret.storageAccountKeyKey | string | `""` | The key of the secret containing the Azure Storage Account Key. |
| clickhouse.backups.azure.storageAccountKey | string | `""` | The storage account key. |
| clickhouse.backups.azure.storageAccountName | string | `""` | The name of the Azure Storage account. |
| clickhouse.backups.azure.storageContainerName | string | `""` | The name of the Azure Storage container. |
| clickhouse.backups.cronJob | object | - | Settings of the CronJob, which override `jobDefaults`: `concurrencyPolicy`, `successfulJobsHistoryLimit`, `failedJobsHistoryLimit` and `ttlSecondsAfterFinished`. Empty or null values are not set. |
| clickhouse.backups.enabled | bool | `false` | If True, enable the backups of the ClickHouse database. |
| clickhouse.backups.gcp | object | - | Config of the GCP Storage used for storing backups remotely. |
| clickhouse.backups.gcp.bucketName | string | `""` | The name of the GCP bucket. |
| clickhouse.backups.gcp.projectName | string | `""` | The name of the GCP project containing the bucket. |
| clickhouse.backups.image | object | `{"pullPolicy":"IfNotPresent","repository":"altinity/clickhouse-backup","tag":"2.8.3"}` | The settings of the Docker image used to run the backup job. |
| clickhouse.backups.jobResources | object | `{"requests":{"cpu":"10m","memory":"128Mi"}}` | Resources of the backup and restore CronJob containers, which call the `clickhouse-backup` sidecar. |
| clickhouse.backups.numToKeepLocal | int | `4` | Number of backups to keep locally. Default: keep last day (e.g. last 4 backups). |
| clickhouse.backups.numToKeepRemote | int | `120` | Number of backups to keep on the remote cloud storage. Default: keep last 30 days (e.g. last 120 backups). |
| clickhouse.backups.podAnnotations | object | `{}` | Extra annotations of the backup and restore jobs pods, merged with the global `podAnnotations`. |
| clickhouse.backups.podLabels | object | `{}` | Extra labels of the backup and restore jobs pods, merged with the global `podLabels`. |
| clickhouse.backups.remoteStorage | string | `""` | The kind of storage used to store backups. Possible values are: "aws_s3", "gcp_bucket", "azure_storage". |
| clickhouse.backups.resources | object | `{"requests":{"cpu":"10m","memory":"128Mi"}}` | Resources of the `clickhouse-backup` sidecar of the ClickHouse pods. Its memory grows while a backup runs, so it has no limit by default. |
| clickhouse.backups.restore.backupName | string | `""` | The name of the backup to restore. If not provided, the latest backup will be restored. |
| clickhouse.backups.restore.enabled | bool | `false` | If True, enable the backup restore cronjob. The cronjob is configured to never run, so it must be manually triggered. |
| clickhouse.backups.schedule | string | `"0 */4 * * *"` | The schedule of the job. The format is the same as the Kubernetes CronJob schedule. Default: every 4 hours |
| clickhouse.databaseName | string | `"analytics"` | The name of the ClickHouse database. |
| clickhouse.enabled | bool | `false` |  |
| clickhouse.image.pullPolicy | string | `"IfNotPresent"` |  |
| clickhouse.image.repository | string | `"clickhouse/clickhouse-server"` |  |
| clickhouse.image.tag | string | `"26.8.36-alpine"` |  |
| clickhouse.ingestionBatchSize | int | `25000` | The size of the batches used to ingest data into ClickHouse. |
| clickhouse.keeper.affinity | object | `{}` |  |
| clickhouse.keeper.enabled | bool | `false` |  |
| clickhouse.keeper.image | object | `{"pullPolicy":"IfNotPresent","repository":"clickhouse/clickhouse-keeper","tag":"26.8.36"}` | The ClickHouse Keeper version to use (Docker image tag). |
| clickhouse.keeper.podAnnotations | object | `{}` | Extra annotations of the ClickHouse Keeper pods, merged with the global `podAnnotations`. |
| clickhouse.keeper.podLabels | object | `{}` | Extra labels of the ClickHouse Keeper pods, merged with the global `podLabels`. |
| clickhouse.keeper.replicas | int | `1` |  |
| clickhouse.keeper.resources | object | `{"limits":{"memory":"4Gi"},"requests":{"cpu":"100m","memory":"512Mi"}}` | Resources of the ClickHouse Keeper container. Without a memory request, the memory limit is also the request. |
| clickhouse.keeper.storage | object | `{"size":"32Gi","storageClassName":"default"}` | Storage configuration of the ClickHouse Keeper instances. |
| clickhouse.keeper.tolerations | list | `[]` |  |
| clickhouse.keeper.topologySpreadConstraints | list | - | Topology spread constraints of the ClickHouse Keeper pods, for example to spread the replicas across zones. Rendered as a template. The operator labels the pods with `clickhouse-keeper.altinity.com/chk`, set to the name of the Keeper installation. |
| clickhouse.keeper.volumeMounts | list | `[]` | Additional volumeMounts on ClickHouse Keeper pods. |
| clickhouse.keeper.volumes | list | `[]` | Additional volumes on the ClickHouse Keeper pods. |
| clickhouse.logLevel | string | `"information"` | ClickHouse server log level. |
| clickhouse.maxServerMemoryUsageToRamRatio | string | `"0.8"` | Fraction of RAM ClickHouse is allowed to use. |
| clickhouse.operatorCredentials | object | - | Credentials the ClickHouse operator uses to connect to ClickHouse, for metrics and schema maintenance. They are stored in the secret `clickhouse-operator-credentials`, in the namespace of the release, with the keys `username` and `password`. The operator and its metrics exporter do not start until this secret exists. |
| clickhouse.operatorCredentials.createSecret | bool | `true` | If true, the chart creates the secret with `altinity-clickhouse-operator.secret.username` and `altinity-clickhouse-operator.secret.password`. Set to false to create the secret yourself, for example with External Secrets. |
| clickhouse.podAnnotations | object | `{}` | Extra annotations of the ClickHouse server pods, merged with the global `podAnnotations`. |
| clickhouse.podLabels | object | `{}` | Extra labels of the ClickHouse server pods, merged with the global `podLabels`. |
| clickhouse.replicas | int | `1` | The number of ClickHouse replicas. |
| clickhouse.resources | object | `{"limits":{"memory":"13Gi"},"requests":{"cpu":1,"memory":"13Gi"}}` | Resources of the ClickHouse server container. |
| clickhouse.storage | object | `{"size":"128Gi","storageClassName":"default"}` | Persistent storage settings. |
| clickhouse.tolerations | list | `[]` |  |
| clickhouse.topologySpreadConstraints | list | - | Topology spread constraints of the ClickHouse server pods, for example to spread the replicas across zones. Rendered as a template. The operator labels the pods with `clickhouse.altinity.com/chi`, set to the name of the ClickHouse installation. |
| clickhouse.volumeMounts | list | `[]` | Additional volumeMounts on ClickHouse pods. |
| clickhouse.volumes | list | `[]` | Additional volumes on the ClickHouse pods. |
| clusterIssuer | object | `{"email":"support@nebuly.ai","enabled":false,"ingressClass":"nginx","name":"letsencrypt"}` | Optional cert-manager cluster issuer. @default -- |
| collector | object | `{"config":{"exporters":{"otlp_http/tempo":{"auth":{"authenticator":"basicauth/prw"},"endpoint":"https://tempo.monitor.nebuly.com"},"prometheus_remote_write":{"auth":{"authenticator":"basicauth/prw"},"endpoint":"https://prometheus.monitor.nebuly.com/api/v1/write","external_labels":{"platform_nebuly_com_hosting":"${env:TELEMETRY_TENANT}","platform_nebuly_com_version":"${env:PLATFORM_VERSION}"},"resource_to_telemetry_conversion":{"enabled":true}}},"extensions":{"basicauth/prw":{"client_auth":{"password":"${env:TELEMETRY_API_KEY}","username":"${env:TELEMETRY_TENANT}"}},"health_check":{}},"processors":{"batch":{"send_batch_max_size":2048,"send_batch_size":1024,"timeout":"5s"},"memory_limiter":{"check_interval":"1s","limit_percentage":75,"spike_limit_percentage":15},"resource/nebuly":{"attributes":[{"action":"upsert","key":"platform_nebuly_com_version","value":"${env:PLATFORM_VERSION}"},{"action":"upsert","key":"platform_nebuly_com_hosting","value":"${env:TELEMETRY_TENANT}"}]},"resource_detection":{"detectors":["gcp","azure"],"override":false,"timeout":"5s"},"resource_detection/eks":{"detectors":["eks"],"eks":{"node_from_env_var":"OTEL_K8S_NODE_NAME"},"override":false,"timeout":"15s"}},"receivers":{"otlp":{"protocols":{"grpc":{"endpoint":"0.0.0.0:4317","max_recv_msg_size_mib":32},"http":{"endpoint":"0.0.0.0:4318"}}},"prometheus/clickhouse":{"config":{"scrape_configs":[{"job_name":"clickhouse-operator","kubernetes_sd_configs":[{"namespaces":{"names":["${env:OTEL_K8S_NAMESPACE}"]},"role":"endpoints"}],"metrics_path":"/metrics","relabel_configs":[{"action":"keep","regex":"altinity-clickhouse-operator","source_labels":["__meta_kubernetes_service_label_app_kubernetes_io_name"]},{"action":"keep","regex":"ch-metrics","source_labels":["__meta_kubernetes_endpoint_port_name"]}],"scrape_interval":"30s"},{"job_name":"clickhouse-backup","kubernetes_sd_configs":[{"namespaces":{"names":["${env:OTEL_K8S_NAMESPACE}"]},"role":"pod"}],"relabel_configs":[{"action":"keep","regex":"true","source_labels":["__meta_kubernetes_pod_annotation_clickhouse_backup_scrape"]},{"action":"replace","regex":"(.+)","source_labels":["__meta_kubernetes_pod_annotation_clickhouse_backup_path"],"target_label":"__metrics_path__"},{"action":"replace","regex":"(.+);(.+)","replacement":"{{ `$1` }}:{{ `$2` }}","separator":";","source_labels":["__meta_kubernetes_pod_ip","__meta_kubernetes_pod_annotation_clickhouse_backup_port"],"target_label":"__address__"}],"scrape_interval":"30s"}]}}},"service":{"extensions":["health_check","basicauth/prw"],"pipelines":{"metrics":{"exporters":["prometheus_remote_write"],"processors":["memory_limiter","resource_detection","batch"],"receivers":["otlp","prometheus/clickhouse"]},"traces":{"exporters":["otlp_http/tempo"],"processors":["memory_limiter","resource/nebuly","batch"],"receivers":["otlp"]}},"telemetry":{"logs":{"level":"info"},"resource":{"attributes":[{"name":"k8s.namespace.name","value":"${env:OTEL_K8S_NAMESPACE}"},{"name":"k8s.node.name","value":"${env:OTEL_K8S_NODE_NAME}"},{"name":"k8s.node.ip","value":"${env:OTEL_K8S_NODE_IP}"},{"name":"k8s.pod.name","value":"${env:OTEL_K8S_POD_NAME}"},{"name":"k8s.pod.ip","value":"${env:OTEL_K8S_POD_IP}"},{"name":"host.name","value":"${env:OTEL_K8S_NODE_NAME}"}]}}}},"enabled":true,"extraEnvs":[{"name":"TELEMETRY_TENANT","valueFrom":{"secretKeyRef":{"key":"telemetry-tenant","name":"nebuly-telemetry"}}},{"name":"TELEMETRY_API_KEY","valueFrom":{"secretKeyRef":{"key":"telemetry-api-key","name":"nebuly-telemetry"}}}],"extraEnvsFrom":[{"configMapRef":{"name":"nebuly-collector-env"}}],"image":{"repository":"otel/opentelemetry-collector-contrib","tag":"0.154.0"},"mode":"deployment","podLabels":{"app.kubernetes.io/component":"nebuly-collector","app.kubernetes.io/part-of":"nebuly-platform"},"ports":{"otlp":{"containerPort":4317,"enabled":true,"protocol":"TCP","servicePort":4317},"otlp-http":{"containerPort":4318,"enabled":true,"protocol":"TCP","servicePort":4318}},"resources":{"requests":{"cpu":"10m","memory":"256Mi"}}}` | Configuration for the collector subchart. When enabled, a collector is deployed alongside the platform services. |
| collector.enabled | bool | `true` | If True, deploy an OpenTelemetry Collector together with the platform services. |
| collector.resources | object | `{"requests":{"cpu":"10m","memory":"256Mi"}}` | Resources of the collector container. |
| eventIngestion.affinity | object | `{}` |  |
| eventIngestion.fullnameOverride | string | `""` |  |
| eventIngestion.image.pullPolicy | string | `"IfNotPresent"` |  |
| eventIngestion.image.repository | string | `"ghcr.io/nebuly-ai/nebuly-event-ingestion"` |  |
| eventIngestion.image.tag | string | `"v1.19.5"` |  |
| eventIngestion.ingress.annotations | object | `{}` |  |
| eventIngestion.ingress.className | string | `""` |  |
| eventIngestion.ingress.enabled | bool | `false` |  |
| eventIngestion.ingress.hosts[0].host | string | `"chart-example.local"` |  |
| eventIngestion.ingress.hosts[0].paths[0].path | string | `"/"` |  |
| eventIngestion.ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| eventIngestion.ingress.tls | list | `[]` |  |
| eventIngestion.nodeSelector | object | `{}` |  |
| eventIngestion.podAnnotations | object | `{}` |  |
| eventIngestion.podLabels | object | `{}` |  |
| eventIngestion.podSecurityContext.runAsNonRoot | bool | `true` |  |
| eventIngestion.replicaCount | int | `1` |  |
| eventIngestion.resources | object | `{"limits":{"memory":"256Mi"},"requests":{"cpu":"50m","memory":"128Mi"}}` | Resources of the event ingestion container. |
| eventIngestion.rootPath | string | `""` | Example: "/backend-service" |
| eventIngestion.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| eventIngestion.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| eventIngestion.securityContext.runAsNonRoot | bool | `true` |  |
| eventIngestion.sentry | object | `{"dsn":"","enabled":false,"environment":"","profilesSampleRate":0,"tracesSampleRate":0}` | Settings of the Sentry integration. |
| eventIngestion.sentry.dsn | string | `""` | The DSN of the Sentry project |
| eventIngestion.sentry.enabled | bool | `false` | If true, enable the Sentry integration. |
| eventIngestion.sentry.environment | string | `""` | The name of the Sentry environment. |
| eventIngestion.service.port | int | `80` |  |
| eventIngestion.service.type | string | `"ClusterIP"` |  |
| eventIngestion.tolerations | list | `[]` |  |
| eventIngestion.volumeMounts | list | `[]` |  |
| eventIngestion.volumes | list | `[]` |  |
| extraObjects | list | `[]` | Extra Kubernetes objects to deploy with the release, for resources the chart does not template itself (for example an HTTPRoute, an ExternalSecret, a PodDisruptionBudget or a GKE ComputeClass). Each item is either a map or a string, and both are rendered as templates, so they can reference values and helpers, for example `{{ include "nebuly-platform.namespace" . }}`. Objects without a namespace are created in the namespace of the release, like every other namespaced object of the chart. |
| frontend.affinity | object | `{}` |  |
| frontend.authApiUrl | string | `""` | The URL of the API used for authentication (login, SSO, etc.). |
| frontend.backendApiUrl | string | `""` | The URL of the Backend API to which Frontend will make requests. |
| frontend.customIntentConfig | object | `{}` |  |
| frontend.defaultAggregation | string | `"interaction"` | The default aggregation level of the platform. |
| frontend.enableAbTesting | bool | `false` | Enable the AB testing feature. |
| frontend.enableAiSummary | bool | `true` | If set to true, enable the AI summarization feature. |
| frontend.enableCustomVariables | bool | `true` | If true, enable the custom variables feature. |
| frontend.enableHighPerformanceMode | bool | `true` | If true enable High performance mode. This mode increases the performance of  the platform and is suggested for environments with high volumes of data  (more than 1 million interactions per month). |
| frontend.enableLLMIssueHiding | bool | `false` | If True, hide LLM issues from users without the proper role. |
| frontend.enableOldRiskyBehavior | bool | `false` | Feature flag to activate the old risky behavior page. Used for retro-compatibility. |
| frontend.enableSubCategories | bool | `false` | If set to true, enable the sub-categories feature. |
| frontend.faviconPath | string | `"/favicon.svg"` | The relative path to the favicon file. |
| frontend.fullnameOverride | string | `""` |  |
| frontend.image.pullPolicy | string | `"IfNotPresent"` |  |
| frontend.image.repository | string | `"ghcr.io/nebuly-ai/nebuly-frontend"` |  |
| frontend.image.tag | string | `"v2.20.5"` |  |
| frontend.ingress.annotations | object | `{}` |  |
| frontend.ingress.className | string | `""` |  |
| frontend.ingress.enabled | bool | `false` |  |
| frontend.ingress.hosts[0].host | string | `"chart-example.local"` |  |
| frontend.ingress.hosts[0].paths[0].path | string | `"/"` |  |
| frontend.ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| frontend.ingress.tls | list | `[]` |  |
| frontend.nodeSelector | object | `{}` |  |
| frontend.podAnnotations | object | `{}` |  |
| frontend.podLabels | object | `{}` |  |
| frontend.podSecurityContext.runAsNonRoot | bool | `true` |  |
| frontend.replicaCount | int | `1` |  |
| frontend.resources | object | `{"limits":{"memory":"150Mi"},"requests":{"cpu":"50m","memory":"128Mi"}}` | Resources of the frontend containers (v2 and the legacy v1). |
| frontend.rootUrl | string | `""` | The full public facing url you use in browser, used for redirects. |
| frontend.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| frontend.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| frontend.securityContext.runAsNonRoot | bool | `true` |  |
| frontend.sentry | object | `{"dsn":"","enabled":false,"environment":"","replaySessionSampleRate":0,"tracesSampleRate":0}` | Settings of the Sentry integration. |
| frontend.sentry.dsn | string | `""` | The DSN of the Sentry project |
| frontend.sentry.enabled | bool | `false` | If true, enable the Sentry integration. |
| frontend.sentry.environment | string | `""` | The name of the Sentry environment. |
| frontend.sentry.replaySessionSampleRate | int | `0` | The sample rate for replay sessions. |
| frontend.service.port | int | `80` |  |
| frontend.service.type | string | `"ClusterIP"` |  |
| frontend.title | string | `"Nebuly"` | The title of the application. |
| frontend.tolerations | list | `[]` |  |
| frontend.useFaviconAsLogo | bool | `false` |  |
| frontend.v2.enabled | bool | `true` | If true, also deploy the legacy v1 frontend. This creates a separate deployment on the v2 host, alongside the default v2 frontend. |
| frontend.v2.image.pullPolicy | string | `"IfNotPresent"` |  |
| frontend.v2.image.repository | string | `"ghcr.io/nebuly-ai/nebuly-frontend"` |  |
| frontend.v2.image.tag | string | `"v1.84.8"` |  |
| frontend.v2.initContainer | object | - | Settings of the `populate-env-json` init container of the legacy v1 frontend. |
| frontend.v2.initContainer.resources | object | `{"requests":{"cpu":"10m","memory":"32Mi"}}` | Resources of the init container. Set to `null` for no resources. |
| frontend.v2.rootUrl | string | `""` | Public URL of the legacy v1 frontend. If empty, defaults to https://v2.<first frontend ingress host>. |
| frontend.volumeMounts | list | `[]` |  |
| frontend.volumes | list | `[]` |  |
| fullProcessing | object | `{"affinity":{},"deploymentStrategy":{"type":"Recreate"},"enabled":false,"env":[],"fullnameOverride":"","hostIPC":false,"initContainer":{"resources":{"requests":{"cpu":1}}},"modelsCache":{"enabled":false,"size":"128Gi","storageClassName":""},"nodeSelector":{},"nofileLimit":null,"podAnnotations":{},"podLabels":{},"podSecurityContext":{"fsGroup":101,"runAsNonRoot":true},"replicaCount":1,"resources":{"limits":{"nvidia.com/gpu":1},"requests":{"cpu":1}},"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"runAsNonRoot":true},"settings":{"processingDelaySeconds":0},"shmSize":"1Gi","tolerations":[{"effect":"NoSchedule","key":"nvidia.com/gpu","operator":"Exists"}],"volumeMounts":[],"volumes":[]}` | Settings related to the runtime full-processing mode, which replaces the primary and secondary processing CronJobs with an always running Deployment. |
| fullProcessing.enabled | bool | `false` | If true, replaces the processing CronJobs with an always running Deployment. |
| fullProcessing.env | list | `[]` | Additional environment variables, in the standard Kubernetes format. Example: - name: MY_ENV_VAR   value: "my-value" |
| fullProcessing.hostIPC | bool | `false` | Set to True when running on multiple GPUs. |
| fullProcessing.initContainer | object | - | Settings of the `pre-start-models` init container, which downloads the AI models before the full-processing container starts. |
| fullProcessing.initContainer.resources | object | `{"requests":{"cpu":1}}` | Resources of the init container. It runs before the GPU container, so the pod requests the larger of the two. Set to `null` for no resources. |
| fullProcessing.nofileLimit | int | `nil` | Soft limit for open file descriptors (`ulimit -n`) raised before the container process starts. PyTorch's file-descriptor sharing strategy holds one open fd per tensor sent through a multiprocessing queue. Cannot exceed the hard limit inherited from the node. Empty by default, which leaves the container command unchanged. |
| fullProcessing.replicaCount | int | `1` | Number of full-processing replicas. Must be 0 or 1. Set it to 0 to stop the processing without removing the Deployment. |
| fullProcessing.settings.processingDelaySeconds | int | `0` | Seconds of delay between processing. |
| fullProcessing.shmSize | string | `"1Gi"` | Size of the memory-backed `/dev/shm` volume mounted in the full-processing pod. Required by the processing pipeline (e.g. LLM inference) that relies on shared memory. Note: a memory-backed emptyDir counts against the container memory limit. Set to empty/null to disable the volume. |
| google | object | - | Google Agent Platform integration for LLM tasks. Mutually exclusive with `openAi.enabled`. |
| google.enabled | bool | `false` | If true, use Google as the API model provider. |
| google.location | string | `"global"` | GCP region or multi-region (e.g. `europe-west1`). |
| google.project | string | `""` | GCP project ID (Vertex / Gemini). |
| google.tier1ModelDeployment | string | `""` | Model or deployment names for tier 1–3 when `google.enabled` is true. |
| google.useEnterprise | bool | `true` | Use Vertex AI enterprise GenAI APIs when true. |
| imagePullSecrets | list | `[]` |  |
| ingestion | object | `{"generateDbEvents":{"enabled":false,"endDate":"","resources":{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m"}},"startDate":"","tenant":""}}` | Settings for ingestion jobs required during major platform upgrades. Keep everything disabled by default unless you're upgrading the platform to a major release. |
| ingestion.generateDbEvents.enabled | bool | `false` | If True, deploy a CronJob to generate DB events. The CronJob is suspended and configured to never run on schedule; it must be manually triggered. |
| ingestionWorker.affinity | object | `{}` |  |
| ingestionWorker.deploymentStrategy.type | string | `"Recreate"` |  |
| ingestionWorker.env | list | `[]` | Example: - name: MY_ENV_VAR   value: "my-value" |
| ingestionWorker.fullnameOverride | string | `""` |  |
| ingestionWorker.healthCheckPath | string | `""` | Example: /mnt/health-check/healthy.timestamp |
| ingestionWorker.image.pullPolicy | string | `"IfNotPresent"` |  |
| ingestionWorker.image.repository | string | `"ghcr.io/nebuly-ai/nebuly-ingestion-worker"` |  |
| ingestionWorker.image.tag | string | `"v1.117.7"` |  |
| ingestionWorker.livenessProbe | object | `{"exec":{"command":["entrypoints/health_check_cpu.sh","60"]},"initialDelaySeconds":30,"periodSeconds":10,"timeoutSeconds":10}` | Liveness probe of the ingestion worker. `entrypoints/health_check_cpu.sh <seconds>` fails when the worker has not reported healthy for more than that many seconds. |
| ingestionWorker.nodeSelector | object | `{}` |  |
| ingestionWorker.numWorkersFeedbackActions | int | `10` | The number of workers (e.g. coroutines) used to process feedback actions. |
| ingestionWorker.numWorkersInteractions | int | `10` | The number of workers (e.g. coroutines) used to process interactions. |
| ingestionWorker.podAnnotations | object | `{}` |  |
| ingestionWorker.podLabels | object | `{}` |  |
| ingestionWorker.podSecurityContext.runAsNonRoot | bool | `true` |  |
| ingestionWorker.replicaCount | int | `1` |  |
| ingestionWorker.resources.limits.cpu | int | `2` |  |
| ingestionWorker.resources.limits.memory | string | `"2600Mi"` |  |
| ingestionWorker.resources.requests.cpu | string | `"100m"` |  |
| ingestionWorker.resources.requests.memory | string | `"1024Mi"` |  |
| ingestionWorker.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| ingestionWorker.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| ingestionWorker.securityContext.runAsNonRoot | bool | `true` |  |
| ingestionWorker.sentry | object | `{"dsn":"","enabled":false,"environment":"","profilesSampleRate":0,"tracesSampleRate":0}` | Settings of the Sentry integration. |
| ingestionWorker.sentry.dsn | string | `""` | The DSN of the Sentry project |
| ingestionWorker.sentry.enabled | bool | `false` | If true, enable the Sentry integration. |
| ingestionWorker.sentry.environment | string | `""` | The name of the Sentry environment. |
| ingestionWorker.service.port | int | `80` |  |
| ingestionWorker.service.type | string | `"ClusterIP"` |  |
| ingestionWorker.settings.alembicTable | string | `""` |  |
| ingestionWorker.settings.categoryGeneratorMaxIterations | int | `5` |  |
| ingestionWorker.settings.dataObscurationDays | int | `-1` | Number of days for data obscuration in the processing pipeline. |
| ingestionWorker.settings.dataRetentionDays | int | `-1` | The maximum number of days the processing pipeline will keep the data. If set to -1, the data will not be deleted. This parameter only impacts the data seen while processing the data, not the data shown in the platform. |
| ingestionWorker.settings.enablePiiLlm | bool | `false` | Enable use of LLM (pii-removal) to remove the PII during interaction processing. Used by the backend. The ingestion worker does not read this setting. |
| ingestionWorker.settings.enrichInteractionBatchSize | int | `10000` | Batch size of interactions loaded in each step of enrich interactions. |
| ingestionWorker.settings.entitiesBatchSize | int | `20000` | Batch size of entities loaded in each step of aggregate jobs. |
| ingestionWorker.settings.maxNumberOfGenerationLoop | int | `2` |  |
| ingestionWorker.settings.piiEnabledTenants | list | `[]` | List of tenants for which PII detection is enabled. Note that when given this will override the enablePiiLlm setting for the given tenants. Used by the backend. The ingestion worker does not read this setting. |
| ingestionWorker.settings.skipProcessingForProjects | list | `[]` |  |
| ingestionWorker.settings.tasks | object | `{"feedbackAction":true,"interaction":true,"tags":true,"traceInteraction":true}` | Enable or disable internal worker tasks. This is primarily intended for debugging or performance tuning. |
| ingestionWorker.settings.vLLMBatchSize | int | `512` | The mini-batch size used for the LLM inference. |
| ingestionWorker.settings.vLLMBatchTimeout | int | `900` | The timeout in seconds for a single LLM batch inference. |
| ingestionWorker.statementTimeoutSeconds | int | `120` | The timeout in seconds for the database queries. |
| ingestionWorker.tolerations | list | `[]` |  |
| ingestionWorker.volumeMounts | list | `[]` |  |
| ingestionWorker.volumes | list | `[]` |  |
| interactionsAccessControl | object | `{"enabled":false,"openDetailsMode":"disabled","openDetailsRoles":["member","admin"],"redactedRoles":["viewer","member","admin"]}` | Settings for controlling the access to the users interactions stored in the  platform. |
| interactionsAccessControl.enabled | bool | `false` | If true, enable the access control for the interactions, making their details available only to the users with the proper roles. |
| interactionsAccessControl.openDetailsMode | string | `"disabled"` | Possible values: "disabled", "reason". When set to "reason", the users that are allowed to access the interactions details will need to provide a reason for accessing them. |
| interactionsAccessControl.openDetailsRoles | list | `["member","admin"]` | The roles that are subject to the open details mode when the access control is enabled.  If the openDetailsMode is set to "reason", the users with the specified roles will be able to access the interactions details only if they provide a reason.  If the openDetailsMode is set to "disabled", the users with the specified roles won't be able to access the interactions details. |
| interactionsAccessControl.redactedRoles | list | `["viewer","member","admin"]` | The roles for which the input/output fields of the interactions are redacted when the access control is enabled. |
| jobDefaults | object | - | Defaults of every Job and CronJob of the chart. Empty or null values are not set, and the Kubernetes default applies. The CronJobs that the chart runs with `concurrencyPolicy: Forbid` (ClickHouse backups and restore, system log cleanup) keep it. The scheduled CronJobs can override these in their own `cronJob` value (primaryProcessing, monitoring, clickhouse.backups). |
| jobDefaults.concurrencyPolicy | string | `""` | `concurrencyPolicy` of the CronJobs: Allow, Forbid or Replace. |
| jobDefaults.failedJobsHistoryLimit | string | `nil` | Number of failed finished Jobs to keep per CronJob. |
| jobDefaults.successfulJobsHistoryLimit | string | `nil` | Number of successful finished Jobs to keep per CronJob. |
| jobDefaults.ttlSecondsAfterFinished | string | `nil` | Seconds after which a finished Job and its pods are deleted. Applies to the Jobs created by the CronJobs and to the hook Jobs of the chart. |
| kafka.affinity | object | `{}` |  |
| kafka.bootstrapServers | string | `""` | [external] Comma separated list of Kafka brokers. |
| kafka.config."replica.selector.class" | string | `"org.apache.kafka.common.replica.RackAwareReplicaSelector"` |  |
| kafka.controller.affinity | object | `{}` |  |
| kafka.controller.replicas | int | `3` |  |
| kafka.controller.resources.limits.memory | string | `"2048Mi"` |  |
| kafka.controller.resources.requests.cpu | string | `"100m"` |  |
| kafka.controller.resources.requests.memory | string | `"1024Mi"` |  |
| kafka.controller.storage.deleteClaim | bool | `false` |  |
| kafka.controller.storage.size | string | `"10Gi"` |  |
| kafka.controller.storage.type | string | `"persistent-claim"` |  |
| kafka.createTopics | bool | `true` | [external] If True, create the Kafka topics automatically if not present on the specified external Kafka cluster. |
| kafka.entityOperator.topicOperator.resources | object | `{"requests":{"cpu":"10m","memory":"384Mi"}}` | Resources of the topic operator container. |
| kafka.entityOperator.userOperator.resources | object | `{"requests":{"cpu":"10m","memory":"384Mi"}}` | Resources of the user operator container. |
| kafka.existingSecret | object | - | [external] Use an existing secret for Kafka authentication. |
| kafka.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| kafka.existingSecret.sslCaCertKey | string | `""` | The key of the secret containing the CA certificate (in PEM format) used for SSL authentication. |
| kafka.external | bool | `false` | If false, deploy a Kafka cluster together with the platform services. Otherwise, use an existing Kafka cluster. |
| kafka.kraft | string | `"enabled"` | It can be: enabled, disabled, migration, rollback. See https://strimzi.io/docs/operators/latest/deploying#proc-deploy-migrate-kraft-str |
| kafka.krb5Config | string | `""` | [external] Used only when saslMechanism is set to "GSSAPI". The Keberos configuration file used for SASL GSSAPI authentication. |
| kafka.nameOverride | string | `""` | with the provided value. |
| kafka.podAnnotations | object | `{}` | Extra annotations of the Kafka (brokers, controllers and entity operator) pods, merged with the global `podAnnotations`. |
| kafka.podLabels | object | `{}` | Extra labels of the Kafka (brokers, controllers and entity operator) pods, merged with the global `podLabels`. |
| kafka.rack.topologyKey | string | `"topology.kubernetes.io/zone"` |  |
| kafka.replicas | int | `3` | The number of Kafka brokers in the cluster. |
| kafka.resources.limits.memory | string | `"2048Mi"` |  |
| kafka.resources.requests.cpu | string | `"100m"` |  |
| kafka.resources.requests.memory | string | `"1024Mi"` |  |
| kafka.saslGssapiKerberosPrincipal | string | `""` | [external] Used only when saslMechanism is set to "GSSAPI". The principal used for SASL GSSAPI authentication, including the realm. Example: "kafka/kafka.example.com@EXAMPLE.COM" |
| kafka.saslGssapiServiceName | string | `""` | [external] Used only when saslMechanism is set to "GSSAPI". The service name used for SASL GSSAPI authentication, without the realm. Example: "kafka" |
| kafka.saslMechanism | string | `"PLAIN"` | [external] The mechanism used for authentication. Allowed values are: "PLAIN", "GSSAPI", "SCRAM-SHA-512" |
| kafka.saslPassword | string | `""` | [external] The password for connecting to the Kafka cluster with the method SASL/PLAIN. To be provided only when not using an existing secret (see kafka.existingSecret value below). |
| kafka.saslUsername | string | `""` | [external] The username for connecting to the Kafka cluster with the method SASL/PLAIN. To be provided only when not using an existing secret (see kafka.existingSecret value below). |
| kafka.socketKeepAliveEnabled | bool | `true` | If true, the Kafka clients will use the keep alive feature. |
| kafka.storage | object | - | The storage class used for Kafka storage. |
| kafka.topicEventsDlq | object | `{"name":"events-dlq","partitions":1,"replicas":null}` | Settings of the Kafka topic used as dead letter queue. |
| kafka.topicEventsDlq.name | string | `"events-dlq"` | The name of the Kafka topic. |
| kafka.topicEventsDlq.partitions | int | `1` | The number of partitions of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.topicEventsDlq.replicas | string | `nil` | The number of replicas of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.topicEventsMain | object | `{"name":"events-main","partitions":8,"replicas":null}` | Settings of the main Kafka topic used to store events (e.g. interactions) |
| kafka.topicEventsMain.name | string | `"events-main"` | The name of the Kafka topic |
| kafka.topicEventsRetry1 | object | `{"name":"events-retry-1","partitions":2,"replicas":null}` | Settings f the Kafka topic used to retry events that failed processing. |
| kafka.topicEventsRetry1.name | string | `"events-retry-1"` | The name of the Kafka topic. |
| kafka.topicEventsRetry1.partitions | int | `2` | The number of partitions of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.topicEventsRetry1.replicas | string | `nil` | The number of replicas of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.topicEventsRetry2 | object | `{"name":"events-retry-2","partitions":1,"replicas":null}` | Settings of the Kafka topic used to retry events that failed processing (backoff 2). |
| kafka.topicEventsRetry2.name | string | `"events-retry-2"` | The name of the Kafka topic. |
| kafka.topicEventsRetry2.partitions | int | `1` | The number of partitions of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.topicEventsRetry2.replicas | string | `nil` | The number of replicas of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.topicEventsRetry3 | object | `{"name":"events-retry-3","partitions":1,"replicas":null}` | Settings of the Kafka topic used to retry events that failed processing (backoff 3). |
| kafka.topicEventsRetry3.name | string | `"events-retry-3"` | The name of the Kafka topic. |
| kafka.topicEventsRetry3.partitions | int | `1` | The number of partitions of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.topicEventsRetry3.replicas | string | `nil` | The number of replicas of the Kafka topic. Used only for self-hosted Kafka clusters. |
| kafka.user | string | `"nebuly-platform"` | The name of the user used by the services for connecting to the created kafka cluster. |
| kubectl | object | `{"image":{"pullPolicy":"IfNotPresent","repository":"registry.k8s.io/kubectl","tag":"v1.36.8"},"podSecurityContext":{"runAsGroup":65532,"runAsNonRoot":true,"runAsUser":65532},"resources":{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"64Mi"}},"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}}` | Settings of the hook Jobs that run kubectl: the pre-upgrade hook that stops the workloads, and the hook that starts the models sync. |
| kubectl.image | object | `{"pullPolicy":"IfNotPresent","repository":"registry.k8s.io/kubectl","tag":"v1.36.8"}` | Image with kubectl. |
| kubectl.podSecurityContext | object | `{"runAsGroup":65532,"runAsNonRoot":true,"runAsUser":65532}` | Pod security context. The kubectl image runs as root unless a user is set. |
| kubectl.resources | object | `{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"64Mi"}}` | Container resources. |
| kubectl.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}` | Container security context. |
| loki | object | `{"backend":{"replicas":0},"bloomGateway":{"replicas":0},"chunksCache":{"resources":{"limits":{"cpu":"500m","memory":"512Mi"},"requests":{"cpu":"50m","memory":"256Mi"}}},"compactor":{"replicas":0},"deploymentMode":"Monolithic","distributor":{"replicas":0},"enabled":true,"gateway":{"deploymentStrategy":{"rollingUpdate":{"maxSurge":0,"maxUnavailable":1},"type":"RollingUpdate"},"metrics":{"resources":{"requests":{"cpu":"5m","memory":"16Mi"}}},"resources":{"limits":{"cpu":"500m","memory":"512Mi"},"requests":{"cpu":"50m","memory":"256Mi"}}},"indexGateway":{"replicas":0},"ingester":{"replicas":0},"loki":{"auth_enabled":false,"commonConfig":{"replication_factor":1},"compactor":{"compaction_interval":"10m","delete_request_store":"filesystem","retention_delete_delay":"2h","retention_delete_worker_count":150,"retention_enabled":true,"working_directory":"/var/loki/compactor"},"image":{"pullPolicy":"IfNotPresent","registry":"docker.io","repository":"grafana/loki","tag":"3.7.11"},"limits_config":{"allow_structured_metadata":true,"retention_period":"360h","volume_enabled":true},"pattern_ingester":{"enabled":true},"ruler":{"enable_api":true},"schemaConfig":{"configs":[{"from":"2024-04-01","index":{"period":"24h","prefix":"loki_index_"},"object_store":"filesystem","schema":"v13","store":"tsdb"}]},"storage":{"filesystem":{"chunks_directory":"/var/loki/chunks","rules_directory":"/var/loki/rules"},"type":"filesystem"}},"lokiCanary":{"enabled":false},"memcachedExporter":{"resources":{"requests":{"cpu":"5m","memory":"16Mi"}}},"nameOverride":"loki","querier":{"replicas":0},"queryFrontend":{"replicas":0},"queryScheduler":{"replicas":0},"read":{"replicas":0},"resultsCache":{"resources":{"limits":{"cpu":"500m","memory":"512Mi"},"requests":{"cpu":"50m","memory":"256Mi"}}},"sidecar":{"resources":{"requests":{"cpu":"5m","memory":"128Mi"}}},"singleBinary":{"persistence":{"size":"10Gi","storageClass":null},"replicas":1,"resources":{"limits":{"cpu":"500m","memory":"2048Mi"},"requests":{"cpu":"50m","memory":"256Mi"}}},"test":{"enabled":false},"write":{"replicas":0}}` | Settings for Loki, the optional log aggregation system used by the platform. |
| loki.gateway.deploymentStrategy | object | `{"rollingUpdate":{"maxSurge":0,"maxUnavailable":1},"type":"RollingUpdate"}` | The gateway pods have a required anti-affinity on the node hostname, so a new pod cannot start on the node of the old one. Remove the old pod first, so that upgrades do not hang on single-node clusters. |
| loki.loki.image.pullPolicy | string | `"IfNotPresent"` | Docker image pull policy |
| loki.loki.image.registry | string | `"docker.io"` | Docker image registry. |
| loki.loki.image.repository | string | `"grafana/loki"` | Docker image repository |
| loki.loki.image.tag | string | `"3.7.11"` | Overrides the image tag whose default is the chart's appVersion |
| loki.loki.storage | object | filesystem storage on the Loki persistent volume | Where Loki stores chunks and indexes. The default, `filesystem`, keeps them on the persistent volume of the single Loki replica (`loki.singleBinary.persistence`) and needs no object storage. To use object storage (AWS S3, GCS, Azure Blob or any S3-compatible endpoint), set `type` and its settings as documented in the Loki chart, and set `object_store` in `loki.loki.schemaConfig` to the same type. |
| loki.singleBinary.persistence.size | string | `"10Gi"` | Size of the Loki volume, which holds the logs with `filesystem` storage. Changing it on an existing install requires recreating the StatefulSet: see `loki.singleBinary.statefulSetRecreateJob` in the Loki chart. |
| loki.singleBinary.replicas | int | `1` | Number of Loki replicas. Must stay 1 with `filesystem` storage. |
| mcpServer.apiEndpoint | string | `""` | The API endpoint of the MCP server. This is the URL used by the MCP clients to connect to the server |
| mcpServer.enabled | bool | `false` | If True, deploy the MCP server. |
| mcpServer.fullnameOverride | string | `""` |  |
| mcpServer.image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/nebuly-ai/nebuly-mcp-server","tag":"v0.7.1"}` | The image to use for the MCP server deployment. |
| mcpServer.ingress.annotations | object | `{}` |  |
| mcpServer.ingress.className | string | `""` |  |
| mcpServer.ingress.enabled | bool | `false` |  |
| mcpServer.ingress.hosts[0].host | string | `"chart-example.local"` |  |
| mcpServer.ingress.tls | list | `[]` |  |
| mcpServer.oauthClient.clientSecret | string | `""` | Optional explicit client secret (discouraged to set directly in values; prefer an existing Secret). |
| mcpServer.oauthClient.createSecret | bool | `true` | If true, create a Secret holding the MCP OAuth client secret. The Secret value is generated once and then kept stable across upgrades via `lookup`. |
| mcpServer.oauthClient.existingSecret.key | string | `"client-secret"` | Key within the Secret that holds the client secret. |
| mcpServer.oauthClient.existingSecret.name | string | `""` | If set, use an existing Secret (or override the default chart-managed Secret name). |
| mcpServer.podAnnotations | object | `{}` |  |
| mcpServer.podLabels | object | `{}` |  |
| mcpServer.podSecurityContext.runAsNonRoot | bool | `true` |  |
| mcpServer.resources | object | `{"limits":{"cpu":"100m","memory":"512Mi"},"requests":{"cpu":"10m","memory":"128Mi"}}` | Resources of the MCP server deployment. |
| mcpServer.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| mcpServer.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| mcpServer.securityContext.runAsNonRoot | bool | `true` |  |
| mcpServer.sentry | object | `{"dsn":"","enabled":false,"environment":"","profilesSampleRate":0,"tracesSampleRate":0}` | Settings of the Sentry integration. |
| mcpServer.sentry.dsn | string | `""` | The DSN of the Sentry project |
| mcpServer.sentry.enabled | bool | `false` | If true, enable the Sentry integration. |
| mcpServer.sentry.environment | string | `""` | The name of the Sentry environment. |
| mcpServer.service | object | `{"port":80,"type":"ClusterIP"}` | Service of the MCP server deployment. |
| mcpServer.tolerations | list | `[]` |  |
| monitoring | object | - | Settings related to the Monitoring CronJob. |
| monitoring.cronJob | object | - | Settings of the CronJob, which override `jobDefaults`: `concurrencyPolicy`, `successfulJobsHistoryLimit`, `failedJobsHistoryLimit` and `ttlSecondsAfterFinished`. Empty or null values are not set. |
| monitoring.customerName | string | `""` | The name of the customer displayed in the monitoring alerts. |
| monitoring.env | list | `[]` | Additional environment variables, in the standard Kubernetes format. Example: - name: MY_ENV_VAR   value: "my-value" |
| monitoring.excludeJobs | string | `""` | Comma-separated list of job names to be excluded from monitoring. |
| monitoring.includeJobs | string | `""` | Comma-separated list of job names to be included in monitoring. |
| monitoring.proxyUrl | string | `""` | The URL of the proxy to use for sending alerts. |
| monitoring.resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m","memory":"256Mi"}}` | Resources of the monitoring container. |
| monitoring.schedule | string | `"0 22 * * *"` | The schedule of the CronJob. The format is the same as the Kubernetes CronJob schedule. |
| monitoring.timezone | string | `""` | The timezone of the CronJob. If not provided, the default timezone of the Kubernetes cluster will be used. |
| namespaceOverride | string | `""` | Override the namespace. |
| networkPolicy | object | - | Kubernetes NetworkPolicies that restrict the traffic of the platform pods to the known paths. They need a CNI that enforces NetworkPolicies (for example Calico, Cilium or Azure Network Policy Manager). See the "Network policies" section of the README before turning them on. |
| networkPolicy.egress | object | - | Restriction of the outgoing traffic of the platform pods. Needs `networkPolicy.enabled`. |
| networkPolicy.egress.enabled | bool | `false` | If True, every pod of the chart can only open connections to DNS, to the platform components it uses and to the external destinations below. |
| networkPolicy.egress.external | list | `[]` | [NetworkPolicyEgressRules](https://kubernetes.io/docs/reference/kubernetes-api/networking-resources/network-policy-v1/#NetworkPolicySpec) for the destinations outside the release (databases, external Kafka, model provider, storage, telemetry, Kubernetes API), added to the components that need them. Required when egress is enabled, unless `networkPolicy.egress.externalByComponent` is set. |
| networkPolicy.egress.externalByComponent | object | `{}` | External egress rules of a component, used instead of `networkPolicy.egress.external`. Same keys as `networkPolicy.extraIngress`. |
| networkPolicy.enabled | bool | `false` | If True, create the NetworkPolicies. Every pod of the chart then only accepts the traffic listed in the README. Pods of other releases and other workloads in the namespace are not affected. The OpenTelemetry collector and Loki are not covered: use the `networkPolicy` values of their subcharts (`collector.networkPolicy`, `loki.networkPolicy`). |
| networkPolicy.extraIngress | object | `{}` | Extra ingress rules ([NetworkPolicyIngressRule](https://kubernetes.io/docs/reference/kubernetes-api/networking-resources/network-policy-v1/#NetworkPolicySpec)) added to the policy of a component. Keys: `frontend`, `frontendV2`, `backend`, `backendScheduler`, `authService`, `eventIngestion`, `ingestionWorker`, `fullProcessing`, `mcpServer`, `slackBot`, `remoteAccess`, `alloy`, `redis`, `clickhouse`, `clickhouseKeeper`, `processingJobs`, `clickhouseCleanup`, `clickhouseBackups`, `monitoring`, `modelsSync`, `preUpgrade`. For Kafka, use `networkPolicy.kafkaPeers`. |
| networkPolicy.ingressController | object | - | Pods allowed to reach the components exposed through an Ingress (frontend, backend, auth service, event ingestion, MCP server, Slack bot), on their HTTP port only. Empty selectors grant no controller access. Configure at least one selector for Ingress traffic. A pod selector alone matches only pods in the release namespace. |
| networkPolicy.ingressController.namespaceSelector | object | `{}` | Namespace selector of the ingress controller pods, for example `{matchLabels: {kubernetes.io/metadata.name: ingress-nginx}}`. |
| networkPolicy.ingressController.podSelector | object | `{}` | Pod selector of the ingress controller pods, for example `{matchLabels: {app.kubernetes.io/name: ingress-nginx}}`. |
| networkPolicy.kafkaPeers | list | `[]` | Extra [NetworkPolicyPeers](https://kubernetes.io/docs/reference/kubernetes-api/networking-resources/network-policy-v1/#NetworkPolicySpec) allowed to reach the in-cluster Kafka brokers, on top of the platform pods that use Kafka. Strimzi creates the Kafka NetworkPolicies from this list. |
| networkPolicy.monitoring | object | - | Access of a metrics scraper (for example Prometheus) to every port of the platform pods. |
| networkPolicy.monitoring.enabled | bool | `false` | If True, allow the pods selected below to reach every port of the platform pods, ClickHouse and ClickHouse Keeper included. |
| networkPolicy.monitoring.namespaceSelector | object | `{}` | Namespace selector of the scraper pods, for example `{matchLabels: {kubernetes.io/metadata.name: prometheus}}`. Empty means the release namespace. |
| networkPolicy.monitoring.podSelector | object | `{}` | Pod selector of the scraper pods, for example `{matchLabels: {app.kubernetes.io/name: prometheus}}`. Empty means every pod of the selected namespaces, which often run more than the scraper (for example Grafana). |
| networkPolicy.trustedPeers | list | `[]` | [NetworkPolicyPeers](https://kubernetes.io/docs/reference/kubernetes-api/networking-resources/network-policy-v1/#NetworkPolicySpec) allowed to reach every port of the platform pods, the data stores and Kafka included. For example, the router pods of a VPN used by the administrators. |
| openAi | object | - | Optional configuration for the OpenAI integration. If enabled, the specified models on the OpenAI resource will be used to process the collected data. Both OpenAI and Azure OpenAI are supported. |
| openAi.apiKey | string | `""` | The primary API Key of the OpenAI resource, used for authentication. To be provided only when not using an existing secret (see openAi.existingSecret value below). |
| openAi.apiVersion | string | `"2025-03-01-preview"` | The version of the APIs to use. Used only for Azure OpenAI. |
| openAi.enabled | bool | `false` | If true, enable the OpenAI integration. |
| openAi.endpoint | string | `""` | The endpoint of the OpenAI resource. For Azure OpenAI: `https://<resource-name>.openai.azure.com/`. For OpenAI: `https://api.openai.com/v1`. |
| openAi.existingSecret | object | - | Use an existing secret for the Azure OpenAI authentication. |
| openAi.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| openAi.tier1ModelDeployment | string | `""` | Model deployment for complex tasks (tier 1). For Azure OpenAI: the name of the deployment. For OpenAI: the name of the model. |
| openAi.tier2ModelDeployment | string | `""` | Model deployment for medium-complexity tasks (tier 2). For Azure OpenAI: the name of the deployment. For OpenAI: the name of the model. |
| openAi.tier3ModelDeployment | string | `""` | Model deployment for easy tasks (tier 3). For Azure OpenAI: the name of the deployment. For OpenAI: the name of the model. |
| podAnnotations | object | `{}` | Extra annotations added to every pod of the chart. Each component's own `podAnnotations` are merged on top and win on a conflict. Subcharts are not covered, as for `podLabels`. |
| podLabels | object | `{}` | Extra labels added to every pod of the chart. Each component's own `podLabels` are merged on top and win on a conflict. Subcharts (Loki, the Strimzi and ClickHouse operators, the OpenTelemetry collector) are not covered: set their own values instead. |
| postUpgrade | object | `{"migrateInteractionEdits":{"enabled":false,"resources":{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m"}}},"refreshRoTables":{"enabled":false,"resources":{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m"}}}}` | Post-upgrade hooks settings. |
| postUpgrade.migrateInteractionEdits | object | `{"enabled":false,"resources":{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m"}}}` | If True, run a post-install job that migrates the interaction edits logs. |
| postUpgrade.refreshRoTables | object | `{"enabled":false,"resources":{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m"}}}` | If True, run a post-install job that runs a full refresh of the backend RO tables. |
| preUpgrade | object | `{"activeDeadlineSeconds":3600,"backendMigrations":{"resources":{}},"enabled":true,"onlyWhenImagesChange":true,"workerMigrations":{"resources":{}}}` | Pre-upgrade hook settings. See the Upgrades section of the README. |
| preUpgrade.activeDeadlineSeconds | int | `3600` | Seconds each migration Job, and each of the two steps of the Job that stops the workloads, can run before it fails, which fails the upgrade. |
| preUpgrade.backendMigrations.resources | object | `{}` | Resources of the backend migrations Job. When empty, `backend.resources`. |
| preUpgrade.enabled | bool | `true` | If true, stop the workloads that use the databases while the migrations of an upgrade run. With Helm and Flux, an upgrade that changes the ingestion worker or backend image first deletes the backend scheduler, the ingestion worker, the processing (the full-processing Deployment or the process-all CronJob) and every processing run in progress (process-all, reprocess and reset Jobs). It then runs the ingestion worker and backend migrations as Jobs, and the upgrade creates the workloads again. The upgrade waits for the migrations: give it a timeout long enough for them. With ArgoCD, every sync deletes the backend scheduler, the processing and the processing runs first, and creates them again once the ingestion worker and the backend, which run the migrations, are ready. If false, the migrations run in the init containers while the rest of the platform keeps running. |
| preUpgrade.onlyWhenImagesChange | bool | `true` | If true, upgrades with Helm and Flux that do not change the ingestion worker and backend images do not stop anything. Not used by ArgoCD. |
| preUpgrade.workerMigrations.resources | object | `{}` | Resources of the ingestion worker migrations Job. When empty, `ingestionWorker.resources`. |
| primaryProcessing | object | - | Settings related to the Primary processing CronJobs. |
| primaryProcessing.cronJob | object | - | Settings of the CronJob, which override `jobDefaults`: `concurrencyPolicy`, `successfulJobsHistoryLimit`, `failedJobsHistoryLimit` and `ttlSecondsAfterFinished`. Empty or null values are not set. |
| primaryProcessing.env | list | `[]` | Additional environment variables, in the standard Kubernetes format. Example: - name: MY_ENV_VAR   value: "my-value" |
| primaryProcessing.hostIPC | bool | `false` | Set to True when running on multiple GPUs. |
| primaryProcessing.initContainer | object | - | Settings of the `pre-start-models` init container, which downloads the AI models before the primary processing container starts. |
| primaryProcessing.initContainer.resources | object | `{"requests":{"cpu":1}}` | Resources of the init container. It runs before the GPU container, so the pod requests the larger of the two. Set to `null` for no resources. |
| primaryProcessing.modelsCache | object | `{"enabled":false,"size":"128Gi","storageClassName":""}` | Settings of the PVC used to cache AI models. |
| primaryProcessing.nofileLimit | int | `nil` | Soft limit for open file descriptors (`ulimit -n`) raised before the container process starts. PyTorch's file-descriptor sharing strategy holds one open fd per tensor sent through a multiprocessing queue. Cannot exceed the hard limit inherited from the node. Empty by default, which leaves the container command unchanged. |
| primaryProcessing.schedule | string | `"0 23 * * *"` | The schedule of the CronJob. The format is the same as the Kubernetes CronJob schedule. |
| primaryProcessing.shmSize | string | `"1Gi"` | Size of the memory-backed `/dev/shm` volume mounted in the primary processing pods. Required by the processing pipeline (e.g. LLM inference) that relies on shared memory. Note: a memory-backed emptyDir counts against the container memory limit. Set to empty/null to disable the volume. |
| primaryProcessing.timezone | string | `""` | The timezone of the CronJob. If not provided, the default timezone of the Kubernetes cluster will be used. |
| redis.auth | object | `{"password":"nebuly"}` | Password for the Redis instance. |
| redis.enabled | bool | `true` | If True, deploy a Redis instance together with the platform services. |
| redis.image | object | `{"pullPolicy":"IfNotPresent","repository":"redis","tag":"8.6.0-trixie"}` | The Redis image to use for the deployment. |
| redis.podAnnotations | object | `{}` | Extra annotations of the Redis pods, merged with the global `podAnnotations`. |
| redis.podLabels | object | `{}` | Extra labels of the Redis pods, merged with the global `podLabels`. |
| redis.resources | object | `{"limits":{"cpu":"500m","memory":"512Mi"},"requests":{"cpu":"50m","memory":"256Mi"}}` | Resources of the Redis deployment. |
| redis.service | object | `{"port":6379}` | Service port of the Redis deployment. |
| remoteAccess.apiEndpoint | string | `"https://remote-access.nebuly.com"` | The API endpoint used by the remote access agent to connect to the Nebuly support system. |
| remoteAccess.apiToken | string | `""` | The API token used by the remote access agent to authenticate with the Nebuly support system. |
| remoteAccess.enabled | bool | `true` | If True, deploy an agent to allow remote access to the cluster and the platform services from Nebuly support. |
| remoteAccess.fullnameOverride | string | `""` |  |
| remoteAccess.image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/nebuly-ai/nebuly-remote-access","tag":"v0.2.2"}` | The image to use for the remote access agent deployment. |
| remoteAccess.podAnnotations | object | `{}` |  |
| remoteAccess.podLabels | object | `{}` |  |
| remoteAccess.podSecurityContext.runAsNonRoot | bool | `true` |  |
| remoteAccess.resources | object | `{"limits":{"cpu":"100m","memory":"512Mi"},"requests":{"cpu":"10m","memory":"128Mi"}}` | Resources of the remote access agent deployment. |
| remoteAccess.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| remoteAccess.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| remoteAccess.securityContext.runAsNonRoot | bool | `true` |  |
| remoteAccess.sentry | object | `{"dsn":"","enabled":false,"environment":"","profilesSampleRate":0,"tracesSampleRate":0}` | Settings of the Sentry integration. |
| remoteAccess.sentry.dsn | string | `""` | The DSN of the Sentry project |
| remoteAccess.sentry.enabled | bool | `false` | If true, enable the Sentry integration. |
| remoteAccess.sentry.environment | string | `""` | The name of the Sentry environment. |
| remoteAccess.service | object | `{"port":80,"type":"ClusterIP"}` | Service of the remote access agent deployment. |
| remoteAccess.tolerations | list | `[]` |  |
| reprocessing | object | `{"all":{"enabled":false},"cleanTopics":{"enabled":false},"dataRetention":{"activeDeadlineSeconds":604800,"enabled":false,"projectId":"","resources":{"limits":{"memory":"1Gi"},"requests":{"cpu":"50m"}}},"interactions":{"enabled":false},"modelIssues":{"enabled":false},"modelSuggestions":{"enabled":false},"spawnEnrichInteractionNullFullAction":{"enabled":false},"userIntelligence":{"enabled":false}}` | Settings for data reprocessing jobs required during major platform upgrades. Keep everything disabled by default unless you're upgrading the platform to a major release. |
| secretsStore.azure.clientId | string | `""` | The Application ID of the Azure AD application used to access the Azure Key Vault. To be provided only when not using an existing secret (see azure.existingSecret value below). |
| secretsStore.azure.clientSecret | string | `""` | The Application Secret of the Azure AD application used to access the Azure Key Vault. To be provided only when not using an existing secret (see azure.existingSecret value below). |
| secretsStore.azure.existingSecret | object | - | Use an existing secret for the Azure Key Vault authentication. |
| secretsStore.azure.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| secretsStore.azure.keyVaultUrl | string | `""` | The URL of the Azure Key Vault storing the secrets. |
| secretsStore.azure.tenantId | string | `""` | The ID of the Azure Tenant where the Azure Key Vault is located. To be provided only when not using an existing secret (see azure.existingSecret value below). |
| secretsStore.kind | string | `"database"` | Supported values: "database", "azure_keyvault" |
| serviceAccount | object | `{"annotations":{},"create":false,"name":"default"}` | The name of the service account used by the platform services. |
| slackBot.appToken | string | `""` | Slack app-level token. Optional. When empty, it can be configured in the UI. Used only when `slackBot.existingSecret.name` is empty. |
| slackBot.clientId | string | `""` | Slack app client ID. Optional. When empty, it can be configured in the UI. Used only when `slackBot.existingSecret.name` is empty. |
| slackBot.clientSecret | string | `""` | Slack app client secret. Optional. When empty, it can be configured in the UI. Used only when `slackBot.existingSecret.name` is empty. |
| slackBot.enabled | bool | `false` | If true, deploy the Slack bot. |
| slackBot.encryptionKey | string | `""` | Key used to encrypt Slack bot data. Used only when `slackBot.existingSecret.name` is empty. |
| slackBot.existingSecret | object | - | Use an existing secret for the Slack credentials. |
| slackBot.existingSecret.appTokenKey | string | `"slack-app-token"` | Key containing the Slack app token. |
| slackBot.existingSecret.clientIdKey | string | `"slack-client-id"` | Key containing the Slack client ID. |
| slackBot.existingSecret.clientSecretKey | string | `"slack-client-secret"` | Key containing the Slack client secret. |
| slackBot.existingSecret.encryptionKeyKey | string | `"slack-bot-encryption-key"` | Key containing the Slack bot encryption key. |
| slackBot.existingSecret.name | string | `""` | Name of the secret. Can be templated. |
| slackBot.fullnameOverride | string | `""` |  |
| slackBot.image.pullPolicy | string | `"IfNotPresent"` |  |
| slackBot.image.repository | string | `"ghcr.io/nebuly-ai/nebuly-slack-bot"` |  |
| slackBot.image.tag | string | `"v1.0.6"` |  |
| slackBot.ingress | object | - | Ingress for the Slack bot. The bot is served at `/slackbot`. |
| slackBot.podAnnotations | object | `{}` |  |
| slackBot.podLabels | object | `{}` |  |
| slackBot.podSecurityContext.runAsNonRoot | bool | `true` |  |
| slackBot.publicUrl | string | `""` | Public URL of the Slack bot. Required when the bot is enabled. Slack and the backend use it to reach the bot. |
| slackBot.resources.limits.memory | string | `"800Mi"` |  |
| slackBot.resources.requests.memory | string | `"350Mi"` |  |
| slackBot.securityContext.allowPrivilegeEscalation | bool | `false` |  |
| slackBot.securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| slackBot.securityContext.runAsNonRoot | bool | `true` |  |
| slackBot.service.port | int | `80` |  |
| slackBot.service.type | string | `"ClusterIP"` |  |
| slackBot.tolerations | list | `[]` |  |
| strimzi.enabled | bool | `false` |  |
| strimzi.generatePodDisruptionBudget | bool | `false` |  |
| strimzi.resources.requests.cpu | string | `"50m"` |  |
| telemetry.alloy | object | - | Settings of the Grafana Alloy log collector, which replaces Promtail. It runs on every node and collects only the logs of Nebuly's containers, for the in-cluster Loki (`loki.enabled`) and, with `sendLogs`, for Nebuly. The deprecated `telemetry.promtail.enabled` and `telemetry.promtail.sendLogs` are still honored when set. |
| telemetry.alloy.enabled | bool | `true` | If True, deploy the Alloy log collector. It is only deployed when the logs have a destination: `loki.enabled` or `telemetry.alloy.sendLogs`. |
| telemetry.alloy.image.pullPolicy | string | `"IfNotPresent"` | Alloy image pull policy. |
| telemetry.alloy.image.repository | string | `"docker.io/grafana/alloy"` | Alloy image repository. |
| telemetry.alloy.image.tag | string | `"v1.22.0"` | Alloy image tag. |
| telemetry.alloy.podAnnotations | object | `{}` | Extra annotations of the Alloy pods, merged with the global `podAnnotations`. |
| telemetry.alloy.podLabels | object | `{}` | Extra labels of the Alloy pods, merged with the global `podLabels`. |
| telemetry.alloy.rbac.namespaced | bool | `false` | If True, give Alloy a Role and RoleBinding in the release namespace instead of a ClusterRole and ClusterRoleBinding, and discover only the pods of that namespace. All the pods whose logs Alloy collects run in the release namespace. |
| telemetry.alloy.resources | object | `{"requests":{"cpu":"20m","memory":"128Mi"}}` | Resources of the Alloy container. |
| telemetry.alloy.sendLogs | bool | `false` | If True, also send the collected logs to Nebuly, with the telemetry credentials. |
| telemetry.alloy.tolerations | list | - | Tolerations of the Alloy pods. Alloy must run on every node with platform pods to collect their logs. When not set, Alloy tolerates the Azure spot taint and the `primaryProcessing.tolerations` and `clickhouse.tolerations`. When set, the list replaces those defaults: set it to `[]` for no tolerations. On GKE, add the `cloud.google.com/compute-class` taint of the compute classes the platform uses. |
| telemetry.apiKey | string | `""` | The API key used to authenticate with the telemetry service. To be provided only when not using an existing secret (see telemetry.existingSecret value below). |
| telemetry.enabled | bool | `true` | If True, enable telemetry collection. Collected telemetry data consists of anonymous usage statistics and error reports. |
| telemetry.existingSecret | object | - | Use an existing secret for telemetry credentials. |
| telemetry.existingSecret.apiKeyKey | string | `"telemetry-api-key"` | The key of the secret containing the API key. |
| telemetry.existingSecret.name | string | `"nebuly-telemetry"` | Name of the secret. |
| telemetry.existingSecret.tenantKey | string | `"telemetry-tenant"` | The key of the secret containing the tenant code. |
| telemetry.gtmId | string | `""` | The Google Tag Manager (GTM) Id. |
| telemetry.mixpanel | object | `{"enabled":true}` | If True, enable the Mixpanel integration for telemetry. |
| telemetry.notifications | object | `{"enabled":false}` | If True, enable the notification integration for telemetry. |
| telemetry.proxyUrl | string | `""` | The URL of the proxy server used to send telemetry data through. |
| telemetry.tenant | string | `""` | Code of the tenant to which the telemetry data will be associated. To be provided only when not using an existing secret (see telemetry.existingSecret value below). |

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| Dario Cantella | <d.cantella@nebuly.ai> | <https://github.com/Dariocent> |
| Diego Fiori | <d.fiori@nebuly.ai> | <https://github.com/diegofiori> |

## Source Code

* <https://github.com/nebuly-ai/helm-charts>
