{{/*
*********************************************************************
* Shared
*********************************************************************
*/}}

{{/*
Expand the name of the chart.
*/}}
{{- define "nebuly-platform.name" -}}
{{- .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "nebuly-platform.namespace" -}}
{{- if .Values.namespaceOverride }}
{{- .Values.namespaceOverride }}
{{- else }}
{{- .Release.Namespace }}
{{- end }}
{{- end }}

{{- define "telemetry.tenant" }}
{{- .Values.telemetry.tenant | default .Release.Name }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "nebuly-platform.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "nebuly-platform.labels" -}}
helm.sh/chart: {{ include "nebuly-platform.chart" . }}
{{ include "nebuly-platform.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "nebuly-platform.selectorLabels" -}}
app.kubernetes.io/name: {{ include "nebuly-platform.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/part-of: {{ .Chart.Name }}
{{- end }}

{{/*
Common annotations
*/}}
{{- define "nebuly-platform.annotations" -}}
nebuly.com/release-name: {{ .Release.Name }}
{{- with .Values.annotations }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
*********************************************************************
* Collector
*********************************************************************
*/}}
{{- define "nebuly-platform.collectorEndpoint" -}}
{{- printf "http://%s-collector:4317" .Release.Name -}}
{{- end }}

{{/*
HTTP OTLP endpoint (port 4318). Used by the frontend, which exports over HTTP
rather than gRPC.
*/}}
{{- define "nebuly-platform.collectorHttpEndpoint" -}}
{{- printf "http://%s-collector:4318/" .Release.Name -}}
{{- end }}

{{- define "collector.fullname" -}}
{{- printf "%s-collector" .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{- define "collector.labels" -}}
{{- include "collector.selectorLabels" . }}
{{- end }}

{{- define "collector.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-collector
{{- end }}

{{/*
*********************************************************************
* Hooks
*********************************************************************
*/}}
{{- define "postUpgrade.refreshRoLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
helm.sh/chart: {{ include "nebuly-platform.chart" . }}
app.kubernetes.io/component: nebuly-backend
{{- end }}

{{- define "postUpgrade.migrateInteractionEditsLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
helm.sh/chart: {{ include "nebuly-platform.chart" . }}
app.kubernetes.io/component: nebuly-backend
{{- end }}

{{- define "postUpgrade.refreshAggregatesConfigLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
helm.sh/chart: {{ include "nebuly-platform.chart" . }}
app.kubernetes.io/component: nebuly-backend
{{- end }}

{{- define "ingestion.generateDbEventsLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
helm.sh/chart: {{ include "nebuly-platform.chart" . }}
app.kubernetes.io/component: nebuly-backend
{{- end }}

{{/*
*********************************************************************
* Backend
*********************************************************************
*/}}
{{- define "backend.labels" -}}
{{- include "backend.selectorLabels" . }}
{{- end }}

{{- define "backend.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-backend
{{- end }}

{{- define "backend.url" -}}
http://{{ include "backend.fullname" . }}.{{ include "nebuly-platform.namespace" . }}.svc.cluster.local:{{ .Values.auth.service.port }}{{ .Values.backend.rootPath }}
{{- end }}

{{- define "backend.fullname" -}}
{{- if .Values.backend.fullnameOverride }}
{{- .Values.backend.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "backend" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
True when the platform service account is already defined, either because the
chart creates it or because a name other than the namespace default is set.
*/}}
{{- define "backend.serviceAccountDefined" -}}
{{- if or .Values.serviceAccount.create (and .Values.serviceAccount.name (ne .Values.serviceAccount.name "default")) }}true{{ end -}}
{{- end -}}

{{/*
ServiceAccount used by the backend and its scheduler.
When processing-jobs RBAC is enabled and no platform service account is
defined, the chart creates a dedicated account. Otherwise the configured
service account is used.
*/}}
{{- define "backend.serviceAccountName" -}}
{{- if and .Values.backend.processingJobsRbac.enabled (not (include "backend.serviceAccountDefined" .)) -}}
{{- include "backend.fullname" . -}}
{{- else -}}
{{- .Values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{/*

*********************************************************************
* Backend Scheduler
*********************************************************************
*/}}
{{- define "backendScheduler.labels" -}}
{{- include "backendScheduler.selectorLabels" . }}
{{- end }}

{{- define "backendScheduler.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-backend-scheduler
{{- end }}

{{- define "backendScheduler.fullname" -}}
{{- printf "%s-%s" .Release.Name "backend-scheduler" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
*********************************************************************
* Model Registry
*********************************************************************
*/}}
{{- define "modelRegistry.fullname" -}}
{{- printf "%s-%s" .Release.Name "model-registry" | trunc 63 | trimSuffix "-" }}
{{- end }}



{{/*
*********************************************************************
* Event Ingestion
*********************************************************************
*/}}
{{- define "eventIngestion.labels" -}}
{{- include "eventIngestion.selectorLabels" . }}
{{- end }}

{{- define "eventIngestion.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-event-ingestion
{{- end }}

{{- define "eventIngestion.fullname" -}}
{{- if .Values.eventIngestion.fullnameOverride }}
{{- .Values.eventIngestion.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "event-ingestion" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
*********************************************************************
* Ingestion Worker
*********************************************************************
*/}}
{{- define "ingestionWorker.labels" -}}
{{- include "ingestionWorker.selectorLabels" . }}
{{- end }}

{{- define "ingestionWorker.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-ingestion-worker
{{- end }}

{{- define "ingestionWorker.fullname" -}}
{{- if .Values.ingestionWorker.fullnameOverride }}
{{- .Values.ingestionWorker.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "ingestion-worker" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{- define "fullProcessing.fullname" -}}
{{- if .Values.ingestionWorker.fullnameOverride }}
{{- .Values.fullProcessing.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "full-processing" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{- define "fullProcessing.labels" -}}
{{- include "fullProcessing.selectorLabels" . }}
{{- end }}

{{- define "fullProcessing.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-full-processing
{{- end }}

{{- define "fullProcessing.modelsCache.name" -}}
{{- printf "%s-%s" .Release.Name "full-processing-models-cache" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "primaryProcessing.modelsCache.name" -}}
{{- printf "%s-%s" .Release.Name "primary-models-cache" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "primaryProcessing.commonLabels" -}}
platform.nebuly.com/processing-stage: primary
{{- end }}

{{/*
*********************************************************************
* Cronjob Primary - Process all
*********************************************************************
*/}}
{{- define "jobProcessAll.labels" -}}
{{ include "nebuly-platform.selectorLabels" . }}
{{ include "primaryProcessing.commonLabels" . }}
app.kubernetes.io/component: nebuly-ingestion-worker
{{- end }}

{{- define "jobProcessAll.fullname" -}}
{{- printf "%s-%s" .Release.Name "process-all" | trunc 63 | trimSuffix "-" }}
{{- end }}


{{/*
*********************************************************************
* Models Sync Job
*********************************************************************
*/}}
{{- define "modelsSync.labels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: models-sync
{{- end }}

{{- define "modelsSync.fullname" -}}
{{- printf "%s-%s" .Release.Name "models-sync" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- /* Not the CronJob name: Helm would delete a Secret of that name, a release resource up to
v1.114, at the end of the upgrade that turns it into a hook. */}}
{{- define "modelsSync.credentialsSecretName" -}}
{{- printf "%s-%s" .Release.Name "models-sync-credentials" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "modelsSync.secretName" -}}
{{- (tpl .Values.aiModels.sync.source.existingSecret.name . ) | default (include "modelsSync.credentialsSecretName" .) }}
{{- end }}

{{- /* The sync starts before the migrations, so the processing does not wait for it after them.
Params: root, weight, helmDeletePolicy, argoDeletePolicy. */}}
{{- define "modelsSync.hookAnnotations" -}}
helm.sh/hook: pre-install,pre-upgrade
helm.sh/hook-weight: {{ .weight | quote }}
helm.sh/hook-delete-policy: {{ .helmDeletePolicy }}
argocd.argoproj.io/hook: PreSync
argocd.argoproj.io/sync-wave: {{ .weight | quote }}
argocd.argoproj.io/hook-delete-policy: {{ .argoDeletePolicy }}
{{- end }}

{{/*

*********************************************************************
* Auth Service
*********************************************************************
*/}}
{{- define "authService.labels" -}}
{{- include "authService.selectorLabels" . }}
{{- end }}

{{- define "authService.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-auth-service
{{- end }}

{{- define "authService.url" -}}
http://{{ include "authService.fullname" . }}.{{ include "nebuly-platform.namespace" . }}.svc.cluster.local:{{ .Values.auth.service.port }}
{{- end }}

{{- define "authService.fullname" -}}
{{- if .Values.auth.fullnameOverride }}
{{- .Values.auth.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "auth-service" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
*********************************************************************
* Frontend
*********************************************************************
*/}}
{{- define "frontend.labels" -}}
{{- include "frontend.selectorLabels" . }}
{{- end }}

{{- define "frontend.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-frontend
{{- end }}

{{- define "frontend.url" -}}
http://{{ include "frontend.fullname" . }}.{{ include "nebuly-platform.namespace" . }}.svc.cluster.local:{{ .Values.frontend.service.port }}
{{- end }}

{{- define "frontend.v2.host" -}}
{{- if .Values.frontend.v2.rootUrl -}}
{{- (urlParse .Values.frontend.v2.rootUrl).host -}}
{{- else -}}
v2.{{ (index .Values.frontend.ingress.hosts 0).host }}
{{- end -}}
{{- end }}

{{- define "frontend.v2.url" -}}
{{- if .Values.frontend.v2.rootUrl -}}
{{- .Values.frontend.v2.rootUrl -}}
{{- else -}}
https://v2.{{ (index .Values.frontend.ingress.hosts 0).host }}
{{- end -}}
{{- end }}

{{- define "frontend.corsOrigins" -}}
{{- $origins := list -}}
{{- if .Values.frontend.rootUrl -}}
{{- $origins = append $origins .Values.frontend.rootUrl -}}
{{- end -}}
{{- if .Values.frontend.v2.enabled -}}
{{- $legacy := include "frontend.v2.url" . -}}
{{- if not (has $legacy $origins) -}}
{{- $origins = append $origins $legacy -}}
{{- end -}}
{{- end -}}
{{- $origins | toJson -}}
{{- end }}

{{- define "frontend-v2.labels" -}}
{{- include "frontend-v2.selectorLabels" . }}
{{- end }}

{{- define "frontend-v2.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-frontend-v2
{{- end }}

{{- define "frontend.fullname" -}}
{{- if .Values.frontend.fullnameOverride }}
{{- .Values.frontend.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "frontend" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
loginModes is a comma-separated string. env.js needs a JSON array of trimmed values.
*/}}
{{- define "frontend.loginModes" -}}
{{- $modes := list -}}
{{- range splitList "," .Values.auth.loginModes -}}
{{- $mode := trim . -}}
{{- if $mode -}}
{{- $modes = append $modes $mode -}}
{{- end -}}
{{- end -}}
{{- $modes | toJson -}}
{{- end -}}


{{/*
*********************************************************************
* External Kafka
*********************************************************************
*/}}
{{- define "externalKakfaSecretName" -}}
{{- printf "%s-%s" .Release.Name "external-kafka" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "externalKakfaConfigMapName" -}}
{{- printf "%s-%s" .Release.Name "external-kafka" | trunc 63 | trimSuffix "-" }}
{{- end }}


{{/*
*********************************************************************
* Feature Flags
*********************************************************************
*/}}
{{- define "nebuly.apiModelProvider" -}}
{{- if .Values.google.enabled -}}
google
{{- else if .Values.openAi.enabled -}}
openai
{{- else -}}
openai
{{- end -}}
{{- end -}}

{{- define "nebuly.tier1ModelDeployment" -}}
{{- if .Values.google.enabled -}}
{{- .Values.google.tier1ModelDeployment -}}
{{- else -}}
{{- .Values.openAi.tier1ModelDeployment -}}
{{- end -}}
{{- end -}}

{{- define "nebuly.tier2ModelDeployment" -}}
{{- if .Values.google.enabled -}}
{{- .Values.google.tier2ModelDeployment -}}
{{- else -}}
{{- .Values.openAi.tier2ModelDeployment -}}
{{- end -}}
{{- end -}}

{{- define "nebuly.tier3ModelDeployment" -}}
{{- if .Values.google.enabled -}}
{{- .Values.google.tier3ModelDeployment -}}
{{- else -}}
{{- .Values.openAi.tier3ModelDeployment -}}
{{- end -}}
{{- end -}}

{{- define "featureTranslationsEnabled" -}}
{{- if or .Values.openAi.enabled .Values.google.enabled -}}
true
{{- else -}}
false
{{- end -}}
{{- end -}}



{{/*
*********************************************************************
* ClickHouse
*********************************************************************
*/}}
{{- define "clickhouse.labels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: clickhouse
{{- end -}}

{{/*
*********************************************************************
* Loki
*********************************************************************
*/}}
{{- define "loki.fullname" -}}
{{- printf "%s-%s" .Release.Name "loki" | trunc 63 | trimSuffix "-" }}
{{- end -}}

{{/*

*********************************************************************
* Redis
*********************************************************************
*/}}

{{- define "redis.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-redis
{{- end }}

{{- define "redis.labels" -}}
{{- include "redis.selectorLabels" . }}
{{- end }}

{{- define "redis.fullname" -}}
{{- printf "%s-%s" .Release.Name "redis" | trunc 63 | trimSuffix "-" }}
{{- end }}


{{/*

*********************************************************************
* Remote Access
*********************************************************************
*/}}
{{- define "remoteAccess.labels" -}}
{{- include "remoteAccess.selectorLabels" . }}
{{- end }}

{{- define "remoteAccess.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-remote-access
{{- end }}

{{- define "remoteAccess.url" -}}
http://{{ include "remoteAccess.fullname" . }}.{{ include "nebuly-platform.namespace" . }}.svc.cluster.local:{{ .Values.remoteAccess.service.port }}
{{- end }}

{{- define "remoteAccess.fullname" -}}
{{- if .Values.remoteAccess.fullnameOverride }}
{{- .Values.remoteAccess.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "remote-access" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*

*********************************************************************
* MCP Server
*********************************************************************
*/}}

{{- define "mcpServer.labels" -}}
{{- include "mcpServer.selectorLabels" . }}
{{- end }}

{{- define "mcpServer.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-mcp-server
{{- end }}

{{- define "mcpServer.url" -}}
http://{{ include "mcpServer.fullname" . }}.{{ include "nebuly-platform.namespace" . }}.svc.cluster.local:{{ .Values.mcpServer.service.port }}
{{- end }}

{{- define "mcpServer.fullname" -}}
{{- if .Values.mcpServer.fullnameOverride }}
{{- .Values.mcpServer.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "mcp-server" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
*********************************************************************
* Slack Bot
*********************************************************************
*/}}

{{- define "slackBot.labels" -}}
{{- include "slackBot.selectorLabels" . }}
{{- end }}

{{- define "slackBot.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: nebuly-slack-bot
{{- end }}

{{- define "slackBot.fullname" -}}
{{- if .Values.slackBot.fullnameOverride }}
{{- .Values.slackBot.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name "slack-bot" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{- define "slackBot.secretName" -}}
{{- if .Values.slackBot.existingSecret.name -}}
{{- tpl .Values.slackBot.existingSecret.name . -}}
{{- else -}}
{{- include "slackBot.fullname" . -}}
{{- end -}}
{{- end }}


{{/*
Pod labels: the global podLabels merged with the component's own, which win on a conflict.
Renders nothing when both are empty.
Usage: include "nebuly-platform.podLabels" (dict "root" $ "values" .Values.<component>.podLabels)
*/}}
{{- define "nebuly-platform.podLabels" -}}
{{- $merged := merge (deepCopy (.values | default dict)) (deepCopy (.root.Values.podLabels | default dict)) -}}
{{- with $merged }}{{ toYaml . }}{{ end -}}
{{- end -}}

{{/*
Pod annotations: the global podAnnotations merged with the component's own, which win on a
conflict. Renders nothing when both are empty.
Usage: include "nebuly-platform.podAnnotations" (dict "root" $ "values" .Values.<component>.podAnnotations)
*/}}
{{- define "nebuly-platform.podAnnotations" -}}
{{- $merged := merge (deepCopy (.values | default dict)) (deepCopy (.root.Values.podAnnotations | default dict)) -}}
{{- with $merged }}{{ toYaml . }}{{ end -}}
{{- end -}}

{{/*
Resolves one job setting. The job's own value wins over the default of the template (for example
Forbid on the ClickHouse backups), which wins over jobDefaults. Null and empty string mean unset;
0 is a value.
Params: root, key, job (map of the job's own settings, optional), default (optional).
*/}}
{{- define "nebuly-platform.jobSetting" -}}
{{- $value := "" -}}
{{- range (list (index (.root.Values.jobDefaults | default dict) .key) .default (index (.job | default dict) .key)) -}}
{{- if and (not (kindIs "invalid" .)) (ne (toString .) "") -}}
{{- /* YAML numbers are float64: print them as integers, never as 1e+06. */ -}}
{{- $value = ternary (toString (int64 .)) (toString .) (kindIs "float64" .) -}}
{{- end -}}
{{- end -}}
{{- $value -}}
{{- end -}}

{{/*
CronJob spec fields from jobDefaults and the job's own settings: concurrencyPolicy and the two
history limits. Renders only the fields that are set.
Params: root, job (optional), defaults (map of template defaults, optional).
*/}}
{{- define "nebuly-platform.cronJobSettings" -}}
{{- $ctx := . -}}
{{- $lines := list -}}
{{- range $key := list "concurrencyPolicy" "successfulJobsHistoryLimit" "failedJobsHistoryLimit" -}}
{{- $value := include "nebuly-platform.jobSetting" (dict "root" $ctx.root "job" $ctx.job "key" $key "default" (index ($ctx.defaults | default dict) $key)) -}}
{{- if ne $value "" -}}
{{- $lines = append $lines (printf "%s: %s" $key $value) -}}
{{- end -}}
{{- end -}}
{{- join "\n" $lines -}}
{{- end -}}

{{/*
Job spec field ttlSecondsAfterFinished from jobDefaults and the job's own settings.
Params: root, job (optional).
*/}}
{{- define "nebuly-platform.jobTtl" -}}
{{- $value := include "nebuly-platform.jobSetting" (dict "root" .root "job" .job "key" "ttlSecondsAfterFinished") -}}
{{- if ne $value "" -}}
ttlSecondsAfterFinished: {{ $value }}
{{- end -}}
{{- end -}}

{{/*
Image reference of a container. An image set in `global.azure.images` under `key` replaces the
image of the component.
Params: root, key, image (the `image` value of the component), defaultTag (optional).
*/}}
{{- define "nebuly-platform.image" -}}
{{- $override := get (((.root.Values.global).azure).images | default dict) .key -}}
{{- if $override -}}
{{ $override.registry }}/{{ $override.image }}:{{ $override.tag }}
{{- else -}}
{{ .image.repository }}:{{ .image.tag | default .defaultTag }}
{{- end -}}
{{- end -}}

{{/*
Image, security context, resources and environment of a kubectl container, with a writable /tmp
from a `tmp` emptyDir volume.
*/}}
{{- define "nebuly-platform.kubectlContainer" -}}
image: "{{ include "nebuly-platform.image" (dict "root" . "key" "kubectl" "image" .Values.kubectl.image) }}"
imagePullPolicy: {{ .Values.kubectl.image.pullPolicy }}
securityContext:
  {{- toYaml .Values.kubectl.securityContext | nindent 2 }}
env:
  # kubectl writes its discovery cache under $HOME.
  - name: HOME
    value: /tmp
resources:
  {{- toYaml .Values.kubectl.resources | nindent 2 }}
volumeMounts:
  - name: tmp
    mountPath: /tmp
{{- end }}
