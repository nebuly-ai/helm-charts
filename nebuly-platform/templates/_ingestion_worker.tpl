{{/*
Env of the ingestion worker image, shared by the ingestion worker Deployment and the jobs.
The jobs report as "nebuly-ingestion-worker-jobs". The Deployment passes
(merge (dict "otelServiceName" "nebuly-ingestion-worker") .) to keep its own name.
*/}}
{{- define "ingestionWorker.commonEnv" -}}
# Misc
- name: ENV
  value: "prod"
- name: TOUCH_EVERY_SECONDS
  value: "10"
{{- if .Values.ingestionWorker.healthCheckPath }}
- name: HEALTH_CHECK_PATH
  value: "{{ .Values.ingestionWorker.healthCheckPath }}"
{{- end }}
# Workers
- name: NUMBER_OF_WORKERS_INTERACTIONS
  value: "{{ .Values.ingestionWorker.numWorkersInteractions }}"
- name: NUMBER_OF_WORKERS_FEEDBACK_ACTIONS
  value: "{{ .Values.ingestionWorker.numWorkersFeedbackActions }}"
# OTEL
- name: OTEL_SERVICE_NAME
  value: {{ .otelServiceName | default "nebuly-ingestion-worker-jobs" | quote }}
- name: OTEL_EXPORTER_OTLP_TRACES_ENDPOINT
  value: "{{ include "nebuly-platform.collectorEndpoint" . }}"
- name: OTEL_EXPORTER_OTLP_METRICS_ENDPOINT
  value: "{{ include "nebuly-platform.collectorEndpoint" . }}"
- name: OTEL_ENABLED
  value: "{{ .Values.collector.enabled }}"
- name: OTEL_METRICS_EXPORTER
  value: "otlp"
# PostgreSQL
- name: POSTGRES_DB
  value: {{ .Values.analyticDatabase.name | quote }}
- name: POSTGRES_SERVER
  value: {{ .Values.analyticDatabase.server | quote }}
- name: POSTGRES_SCHEMA_NAME
  value: {{ .Values.analyticDatabase.schema | quote }}
{{- if .Values.ingestionWorker.settings.alembicTable }}
- name: POSTGRES_ALEMBIC_VERSION_TABLE
  value: {{ .Values.ingestionWorker.settings.alembicTable | quote }}
{{- end }}
- name: "POSTGRES_USER"
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.analyticDatabase.existingSecret.name . ) | default (include "ingestionWorker.fullname" .) }}
      key: {{ .Values.analyticDatabase.existingSecret.userKey | default "analytic-database-user" }}
- name: "POSTGRES_PASSWORD"
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.analyticDatabase.existingSecret.name . ) | default (include "ingestionWorker.fullname" .) }}
      key: {{ .Values.analyticDatabase.existingSecret.passwordKey | default "analytic-database-password" }}
- name: "POSTGRES_STATEMENT_TIMEOUT_SECONDS"
  value: {{ .Values.ingestionWorker.statementTimeoutSeconds | quote }}
# Kafka Settings
{{ include "kafka.commonEnv" . }}
- name: KAFKA_TOPIC_EVENTS_MAIN
  value: "{{ .Values.kafka.topicEventsMain.name }}"
- name: KAFKA_TOPIC_EVENTS_RETRY_1
  value: "{{ .Values.kafka.topicEventsRetry1.name }}"
- name: KAFKA_TOPIC_EVENTS_RETRY_2
  value: "{{ .Values.kafka.topicEventsRetry2.name }}"
- name: KAFKA_TOPIC_EVENTS_RETRY_3
  value: "{{ .Values.kafka.topicEventsRetry3.name }}"
- name: KAFKA_TOPIC_EVENTS_DLQ
  value: "{{ .Values.kafka.topicEventsDlq.name }}"
- name: KAFKA_CREATE_TOPICS
  value: {{ .Values.kafka.createTopics | quote }}
# Platform services
- name: "TENANT_REGISTRY_URL"
  value: {{ include "authService.url" . }}
- name: BACKEND_URL
  value: {{ include "backend.url" . }}
# Sentry
- name: SENTRY_ENABLED
  value: {{ .Values.ingestionWorker.sentry.enabled | quote }}
- name: SENTRY_ENVIRONMENT
  value: {{ .Values.ingestionWorker.sentry.environment | quote }}
- name: SENTRY_DSN
  value: {{ .Values.ingestionWorker.sentry.dsn | quote }}
- name: SENTRY_TRACES_SAMPLE_RATE
  value: {{ .Values.ingestionWorker.sentry.tracesSampleRate | quote }}
- name: SENTRY_PROFILES_SAMPLE_RATE
  value: {{ .Values.ingestionWorker.sentry.profilesSampleRate | quote }}
# Tasks
- name: TRACE_INTERACTION_TASK
  value: {{ .Values.ingestionWorker.settings.tasks.traceInteraction | quote }}
- name: FEEDBACK_ACTION_TASK
  value: {{ .Values.ingestionWorker.settings.tasks.feedbackAction | quote }}
- name: INTERACTION_TASK
  value: {{ .Values.ingestionWorker.settings.tasks.interaction | quote }}
- name: TAGS_TASK
  value: {{ .Values.ingestionWorker.settings.tasks.tags | quote }}
# PII Removal
# Data retention
- name: DATA_RETENTION_DAYS
  value: {{ .Values.ingestionWorker.settings.dataRetentionDays | quote }}
- name: DATA_OBSCURATION_DAYS
  value: {{ .Values.ingestionWorker.settings.dataObscurationDays | quote }}
# Category Generator
- name: AGGREGATES_MAX_NUMBER_OF_GENERATION_LOOP
  value: {{ .Values.ingestionWorker.settings.maxNumberOfGenerationLoop | quote }}
- name: CATEGORY_GENERATOR_MAX_ITERATIONS
  value: {{ .Values.ingestionWorker.settings.categoryGeneratorMaxIterations | quote }}
# Global processing settings
- name: AI_PROCESSING_SKIP_PROJECTS
  value: {{ .Values.ingestionWorker.settings.skipProcessingForProjects | toJson | quote }}
# AI Models pulling
{{ include "aiModels.env" . }}
{{- with .Values.ingestionWorker.env }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{- define "ingestionWorker.modelProviderEnv" -}}
# Models deployments
- name: API_MODEL_PROVIDER
  value: {{ include "nebuly.apiModelProvider" . | quote }}
- name: TIER1_MODEL_DEPLOYMENT
  value: {{ include "nebuly.tier1ModelDeployment" . | quote }}
- name: TIER2_MODEL_DEPLOYMENT
  value: {{ include "nebuly.tier2ModelDeployment" . | quote }}
- name: TIER3_MODEL_DEPLOYMENT
  value: {{ include "nebuly.tier3ModelDeployment" . | quote }}
# OpenAI
- name: OPENAI_API_VERSION
  value: "{{ .Values.openAi.apiVersion }}"
- name: OPENAI_BASE_URL
  value: "{{ .Values.openAi.endpoint }}"
- name: OPENAI_API_KEY
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.openAi.existingSecret.name . ) | default (include "ingestionWorker.fullname" .) }}
      key: {{ .Values.openAi.existingSecret.apiKey | default "openai-api-key" }}
# Google Cloud
- name: GOOGLE_CLOUD_PROJECT
  value: {{ .Values.google.project | quote }}
- name: GOOGLE_CLOUD_LOCATION
  value: {{ .Values.google.location | quote }}
- name: GOOGLE_GENAI_USE_ENTERPRISE
  value: {{ .Values.google.useEnterprise | quote }}
{{- end -}}

{{/*
Volume mounts of the ingestion worker containers and of its pre-upgrade migrations Job.
*/}}
{{- define "ingestionWorker.volumeMounts" -}}
- name: vllm-report-usage
  mountPath: /nonexistent
- name: models-cache
  mountPath: /var/cache/nebuly
  readOnly: false
{{- if eq .Values.kafka.saslMechanism "GSSAPI" }}
- name: krb5-config
  mountPath: /etc/krb5.conf
  subPath: krb5.conf
- name: krb5-keytab
  mountPath: /etc/krb5.keytab
  subPath: krb5.keytab
{{- end }}
{{- if or (not .Values.kafka.external) (.Values.kafka.existingSecret.sslCaCertKey) }}
- name: kafka-cluster-ca-cert
  mountPath: "/etc/kafka"
  readOnly: true
{{- end }}
{{- with .Values.ingestionWorker.volumeMounts }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{/*
Volumes of the ingestion worker pods and of its pre-upgrade migrations Job.
*/}}
{{- define "ingestionWorker.volumes" -}}
- name: vllm-report-usage
  emptyDir: {}
- name: models-cache
  emptyDir: { }
{{- if eq .Values.kafka.saslMechanism "GSSAPI" }}
- name: krb5-config
  configMap:
    name: {{ include "externalKakfaConfigMapName" . }}
    items:
      - key: krb5.conf
        path: krb5.conf
- name: krb5-keytab
  secret:
    secretName: {{ (tpl .Values.kafka.existingSecret.name . ) }}
    items:
      - key: {{ .Values.kafka.existingSecret.saslGssapiKerberosKeytabKey }}
        path: krb5.keytab
{{- end }}
{{- if and (not .Values.kafka.external) (not .Values.kafka.existingSecret.sslCaCertKey) }}
- name: kafka-cluster-ca-cert
  secret:
    secretName: {{ include "kafka.fullname" . }}-cluster-ca-cert
{{- end }}
{{- if .Values.kafka.existingSecret.sslCaCertKey }}
- name: kafka-cluster-ca-cert
  secret:
    secretName: {{ (tpl .Values.kafka.existingSecret.name . ) }}
    items:
      - key: {{ .Values.kafka.existingSecret.sslCaCertKey }}
        path: ca.crt
{{- end }}
{{- with .Values.ingestionWorker.volumes }}
{{ toYaml . }}
{{- end }}
{{- end -}}
