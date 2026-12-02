# Changelog

## v1.113.0

### Features
* AI-generated content marking (EU AI Act, Article 50(2)): responses that return AI-generated text now carry a machine-readable `"ai_generated": true`. The key is omitted when a response has no AI-generated text; it is never `false`.
  - Backend: AI summaries, interaction details and lists, conversations, aggregates, charts, reports and the external API mark the text written by the platform's models, including the interaction `user_query`.
  - Slack bot: answers carry `ai_generated` as the block identifier of their first block and, when posted as regular messages, in their message metadata.
* Bump backend to v1.133.1, frontend to v2.17.2, legacy v1 frontend to v1.84.8, tenant registry to v1.29.1, MCP server to v0.7.1 and Slack bot to v1.0.6.

### Breaking changes
* `POST /api/v1/export-csv` now returns an object, `{"job_id": "..."}`, instead of the bare job id, with `"ai_generated": true` when the export contains AI-generated text. The frontend, legacy v1 frontend and MCP server in this release read the new shape, so upgrade them together with the backend. Clients that call the endpoint directly must read `job_id`.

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
