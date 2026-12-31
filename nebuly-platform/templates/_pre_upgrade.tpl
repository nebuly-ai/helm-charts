{{/*
*********************************************************************
* Pre-upgrade hook
*********************************************************************
*/}}
{{- define "preUpgrade.labels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
helm.sh/chart: {{ include "nebuly-platform.chart" . }}
app.kubernetes.io/component: nebuly-pre-upgrade
{{- end }}

{{- define "preUpgrade.fullname" -}}
{{- printf "%s-%s" .Release.Name "pre-upgrade" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "preUpgrade.backendImage" -}}
{{- include "nebuly-platform.image" (dict "root" . "key" "backend" "image" .Values.backend.image "defaultTag" .Chart.AppVersion) }}
{{- end }}

{{- define "preUpgrade.workerImage" -}}
{{- include "nebuly-platform.image" (dict "root" . "key" "ingestionWorker" "image" .Values.ingestionWorker.image "defaultTag" .Chart.AppVersion) }}
{{- end }}

{{/*
Image of the `migrations` init container of a Deployment returned by lookup.
*/}}
{{- define "preUpgrade.liveMigrationsImage" -}}
{{- range (dig "spec" "template" "spec" "initContainers" list .) -}}
{{- if eq .name "migrations" }}{{ .image }}{{ end -}}
{{- end -}}
{{- end }}

{{/*
How the pre-upgrade hook runs, or empty when it does not run.
- "migrate": an upgrade with Helm or Flux of an installed release whose ingestion worker or
  backend image changes. The hook stops the workloads that use the databases, ingestion worker
  included, then runs the migrations as hook Jobs, before the new version is applied.
- "stop": no installed release found. This is the case with ArgoCD, which renders the chart with
  `helm template`, where lookup finds nothing. The hook runs as a Sync hook in wave 0 and only
  stops the scheduler and the processing: the migrations run in the init containers of the
  ingestion worker (wave 1) and of the backend (wave 3), and the stopped workloads come back in
  waves 2 and 4. On a first install with Helm or Flux, pre-upgrade hooks do not run.
*/}}
{{- define "preUpgrade.mode" -}}
{{- if .Values.preUpgrade.enabled -}}
{{- $namespace := include "nebuly-platform.namespace" . -}}
{{- $backend := lookup "apps/v1" "Deployment" $namespace (include "backend.fullname" .) -}}
{{- if not $backend -}}
stop
{{- else -}}
{{- $worker := lookup "apps/v1" "Deployment" $namespace (include "ingestionWorker.fullname" .) -}}
{{- $migrate := or (not .Values.preUpgrade.onlyWhenImagesChange) (not $worker) -}}
{{- if not $migrate -}}
{{- $migrate = or (ne (include "preUpgrade.liveMigrationsImage" $backend) (include "preUpgrade.backendImage" .)) (ne (include "preUpgrade.liveMigrationsImage" $worker) (include "preUpgrade.workerImage" .)) -}}
{{- end -}}
{{- if $migrate }}migrate{{ end -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/*
JSON list of the Deployments the hook deletes. Both processing workloads are listed whatever the
mode, since an upgrade can switch from one to the other.
Param: the mode.
*/}}
{{- define "preUpgrade.deployments" -}}
{{- $root := .root -}}
{{- $names := list (include "backendScheduler.fullname" $root) -}}
{{- if eq .mode "migrate" -}}
{{- $names = append $names (include "ingestionWorker.fullname" $root) -}}
{{- end -}}
{{- $names = append $names (include "fullProcessing.fullname" $root) -}}
{{- without $names "" | toJson -}}
{{- end }}

{{/*
JSON list of the CronJobs the hook deletes, with the Jobs they are running.
*/}}
{{- define "preUpgrade.cronJobs" -}}
{{- list (include "jobProcessAll.fullname" .) | toJson -}}
{{- end }}

{{/*
Label selector of the processing Jobs of the release: process-all, reprocess and reset runs, the
ones started by hand or by the backend included.
*/}}
{{- define "preUpgrade.processingSelector" -}}
{{- printf "app.kubernetes.io/instance=%s,platform.nebuly.com/processing-stage=primary" .Release.Name -}}
{{- end }}

{{/*
JSON list of the CronJobs that start processing Jobs. The reprocess and reset names are the ones
set in their templates.
*/}}
{{- define "preUpgrade.processingCronJobs" -}}
{{- list (include "jobProcessAll.fullname" .) "reprocess-all" "reprocess-interactions" "reprocess-model-issues" "reprocess-model-suggestions" "reprocess-user-intelligence" "reset-interactions" "reset-model-suggestion" "reset-user-intelligence" "spawn-enrich-interaction-null-full-action" | toJson -}}
{{- end }}

{{/*
JSON list of the running Jobs of the processing CronJobs, found with lookup (so empty with ArgoCD).
Reprocess and reset runs started before the chart labelled them with the release do not match the
processing selector: the hook deletes them by name.
*/}}
{{- define "preUpgrade.runningProcessingJobs" -}}
{{- $owners := include "preUpgrade.processingCronJobs" . | fromJsonArray -}}
{{- $names := list -}}
{{- $jobs := lookup "batch/v1" "Job" (include "nebuly-platform.namespace" .) "" -}}
{{- range (dig "items" list $jobs) -}}
{{- $job := . -}}
{{- if gt (int (dig "status" "active" 0 $job)) 0 -}}
{{- range (dig "metadata" "ownerReferences" list $job) -}}
{{- if and (eq .kind "CronJob") (has .name $owners) -}}
{{- $names = append $names $job.metadata.name -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $names | uniq | toJson -}}
{{- end }}

{{/*
Hook annotations for Helm and Flux (pre-upgrade) and for ArgoCD (Sync hook in the given wave).
ArgoCD ignores the Helm hook annotations when its own are set.
Params: weight, wave, helmDeletePolicy, argoDeletePolicy.
*/}}
{{- define "preUpgrade.hookAnnotations" -}}
helm.sh/hook: pre-upgrade
helm.sh/hook-weight: {{ .weight | quote }}
helm.sh/hook-delete-policy: {{ .helmDeletePolicy }}
argocd.argoproj.io/hook: Sync
argocd.argoproj.io/sync-wave: {{ .wave | quote }}
argocd.argoproj.io/hook-delete-policy: {{ .argoDeletePolicy }}
{{- end }}
