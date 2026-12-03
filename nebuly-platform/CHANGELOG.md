# Changelog

## v1.112.3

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
