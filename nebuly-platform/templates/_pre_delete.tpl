{{/*
*********************************************************************
* Pre-delete hook
*********************************************************************
*/}}
{{- define "preDelete.labels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
helm.sh/chart: {{ include "nebuly-platform.chart" . }}
app.kubernetes.io/component: nebuly-pre-delete
{{- end }}

{{- define "preDelete.fullname" -}}
{{- printf "%s-%s" .Release.Name "pre-delete" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
JSON list of what the hook deletes, in order. Topics go last: a failure on ClickHouse keeps them.
Empty when the hook is disabled. By default it follows preUpgrade.enabled, which is false where the
chart is applied with kubectl: there, a hook is a plain Job, and it would run at once.
*/}}
{{- define "preDelete.steps" -}}
{{- $steps := list -}}
{{- $enabled := .Values.preDelete.enabled -}}
{{- if kindIs "invalid" $enabled -}}
{{- $enabled = .Values.preUpgrade.enabled -}}
{{- end -}}
{{- if $enabled -}}
{{- $clickhouse := list (include "clickhouse.fullname" .) -}}
{{- if .Values.clickhouse.enabled -}}
{{- $steps = append $steps (dict "name" "delete-clickhouse" "group" "clickhouse.altinity.com" "resource" "clickhouseinstallations" "objects" $clickhouse) -}}
{{- end -}}
{{- if .Values.clickhouse.keeper.enabled -}}
{{- $steps = append $steps (dict "name" "delete-keeper" "group" "clickhouse-keeper.altinity.com" "resource" "clickhousekeeperinstallations" "objects" $clickhouse) -}}
{{- end -}}
{{- if not .Values.kafka.external -}}
{{- $topics := list -}}
{{- range list "topicEventsMain" "topicEventsRetry1" "topicEventsRetry2" "topicEventsRetry3" "topicEventsDlq" -}}
{{- $topics = append $topics (index $.Values.kafka .).name -}}
{{- end -}}
{{- $steps = append $steps (dict "name" "delete-topics" "group" "kafka.strimzi.io" "resource" "kafkatopics" "objects" $topics) -}}
{{- end -}}
{{- end -}}
{{- $steps | toJson -}}
{{- end }}

{{/*
Hook annotations for Helm and Flux, and for ArgoCD, which ignores every Helm hook of a chart that
has a hook of its own.
Param: weight.
*/}}
{{- define "preDelete.hookAnnotations" -}}
helm.sh/hook: pre-delete
helm.sh/hook-weight: {{ .weight | quote }}
helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded
argocd.argoproj.io/hook: PreDelete
argocd.argoproj.io/sync-wave: {{ .weight | quote }}
argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded
{{- end }}
