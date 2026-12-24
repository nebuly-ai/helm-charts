{{- define "backend.commonEnv" -}}
- name: K8S_NAMESPACE
  valueFrom:
    fieldRef:
      fieldPath: metadata.namespace
# Database
- name: "MULTI_TENANCY_MODE"
  value: {{ .Values.backend.settings.multiTenancyMode | quote }}
- name: "ANALYTICS_USER"
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.analyticDatabase.existingSecret.name . ) | default (include "backend.fullname" .) }}
      key: {{ .Values.analyticDatabase.existingSecret.userKey | default "analytic-database-user" }}
- name: "ANALYTICS_PASSWORD"
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.analyticDatabase.existingSecret.name . ) | default (include "backend.fullname" .) }}
      key: {{ .Values.analyticDatabase.existingSecret.passwordKey | default "analytic-database-password" }}
- name: ANALYTICS_DB
  value: {{ .Values.analyticDatabase.name | quote }}
- name: ANALYTICS_SERVER
  value: {{ .Values.analyticDatabase.server | quote}}
- name: ANALYTICS_SCHEMA_NAME
  value: {{ .Values.analyticDatabase.schema | quote}}
{{- if .Values.backend.settings.alembicTable }}
- name: ANALYTICS_ALEMBIC_VERSION_TABLE
  value: {{ .Values.backend.settings.alembicTable | quote }}
{{- end }}
- name: COMMON_SCHEMA_NAME
  value: {{ .Values.backend.settings.commonSchema | default .Values.analyticDatabase.schema | quote }}
- name: COMMON_ALEMBIC_VERSION_TABLE
  value: {{ .Values.backend.settings.commonAlembicTable | quote }}
- name: TENANT
  value: {{ include "telemetry.tenant" . | quote }}
# Feature Flags
- name: ENABLE_LLM_ISSUE_HIDING
  value: {{ .Values.frontend.enableLLMIssueHiding | quote }}
- name: PERFORMANCE_MODE
  value: {{ .Values.frontend.enableHighPerformanceMode | quote }}
- name: ENABLE_LLM_PII_REMOVAL
  value: {{ .Values.ingestionWorker.settings.enablePiiLlm | quote }}
- name: PII_MASK_TENANTS
  value: {{ .Values.ingestionWorker.settings.piiEnabledTenants | toJson | quote }}
- name: ENABLE_USER_ANONYMIZATION
  value: {{ .Values.backend.settings.enableUserAnonymization | quote }}
- name: USER_ANONYMIZATION_KEY
  value: {{ .Values.backend.settings.userAnonymizationKey | quote }}
- name: SCRIPT_PROJECT_IDS
  value: {{ .Values.backend.settings.scriptProjectIds | toJson | quote }}
- name: REAL_TENANT
  value: {{ .Values.backend.settings.realTenant | quote }}
- name: TAXONOMY_ROLE_CONFIG
  value: {{ .Values.backend.settings.taxonomyRoleConfig | quote }}
- name: ENABLE_AUDIT_LOGGING
  value: {{ .Values.backend.settings.enableAuditLogging | quote }}
- name: ENABLE_SEGMENTS
  value: {{ .Values.backend.settings.enableSegments | quote }}
- name: LANGFUSE_TRUSTED_HOSTS
  value: {{ join "," .Values.backend.settings.langfuseTrustedHosts | quote }}
# Interactions details access control
- name: INTERACTIONS_DETAILS_ACCESS_CONTROL_ENABLED
  value: {{ .Values.interactionsAccessControl.enabled | quote }}
- name: INTERACTIONS_DETAILS_ACCESS_CONTROL_ROLES
  value: '{{ .Values.interactionsAccessControl.redactedRoles | toJson }}'
# OTEL
- name: OTEL_ENABLED
  value: "{{ .Values.collector.enabled }}"
- name: OTEL_EXPORTER_OTLP_TRACES_ENDPOINT
  value: "{{ include "nebuly-platform.collectorEndpoint" . }}"
- name: OTEL_EXPORTER_OTLP_METRICS_ENDPOINT
  value: "{{ include "nebuly-platform.collectorEndpoint" . }}"
- name: OTEL_METRICS_EXPORTER
  value: "otlp"
# Auth0 stuff
- name: AUTH0_ENABLED
  value: "false"
- name: OAUTH_CLIENT_ID
  value: ""
- name: OAUTH_CLIENT_SECRET
  value: ""
- name: OAUTH_DOMAIN
  value: ""
- name: OAUTH_AUDIENCE
  value: ""
- name: AUTH0_JWKS_URL
  value: ""
- name: AUTH0_DATABASE_CONNECTION
  value: ""
# Oauth
- name: OAUTH_JWKS_URL
  value: "http://{{ include "authService.fullname" . }}:{{ .Values.auth.service.port }}/auth/well-known/jwk.json"
# Internal services
- name: "TENANT_REGISTRY_URL"
  value: {{ include "authService.url" . }}
# Sentry
- name: SENTRY_ENABLED
  value: {{ .Values.backend.sentry.enabled | quote }}
- name: SENTRY_ENVIRONMENT
  value: {{ .Values.backend.sentry.environment | quote }}
- name: SENTRY_DSN
  value: {{ .Values.backend.sentry.dsn | quote }}
- name: SENTRY_TRACES_SAMPLE_RATE
  value: {{ .Values.backend.sentry.tracesSampleRate | quote }}
- name: SENTRY_PROFILES_SAMPLE_RATE
  value: {{ .Values.backend.sentry.profilesSampleRate | quote }}
# Mixpanel
- name: MIXPANEL_ENABLED
  value: {{ .Values.telemetry.mixpanel.enabled | quote }}
- name: MIXPANEL_MODE
  value: "proxy"
- name: MIXPANEL_PROXY_URL
  value: "https://tunnel.monitor.nebuly.com/mixpanel"
- name: MIXPANEL_USERNAME
  valueFrom:
    secretKeyRef:
      {{- if and .Values.telemetry.tenant .Values.telemetry.apiKey }}
      name: nebuly-telemetry
      key: telemetry-tenant
      {{- else }}
      name: {{ tpl .Values.telemetry.existingSecret.name . }}
      key: {{ .Values.telemetry.existingSecret.tenantKey }}
      {{- end }}
- name: MIXPANEL_PASSWORD
  valueFrom:
    secretKeyRef:
      {{- if and .Values.telemetry.tenant .Values.telemetry.apiKey }}
      name: nebuly-telemetry
      key: telemetry-api-key
      {{- else }}
      name: {{ tpl .Values.telemetry.existingSecret.name . }}
      key: {{ .Values.telemetry.existingSecret.apiKeyKey }}
      {{- end }}
- name: ANALYTICS_OVERRIDE_TENANT
  valueFrom:
    secretKeyRef:
      {{- if and .Values.telemetry.tenant .Values.telemetry.apiKey }}
      name: nebuly-telemetry
      key: telemetry-tenant
      {{- else }}
      name: {{ tpl .Values.telemetry.existingSecret.name . }}
      key: {{ .Values.telemetry.existingSecret.tenantKey }}
      {{- end }}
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
- name: OPENAI_BASE_URL
  value: {{ .Values.openAi.endpoint | quote }}
- name: OPENAI_API_KEY
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.openAi.existingSecret.name . ) | default (include "backend.fullname" .) }}
      key: {{ .Values.openAi.existingSecret.apiKey | default "openai-api-key" }}
- name: OPENAI_ORGANIZATION
  value: ""
# Google Cloud
- name: GOOGLE_CLOUD_PROJECT
  value: {{ .Values.google.project | quote }}
- name: GOOGLE_CLOUD_LOCATION
  value: {{ .Values.google.location | quote }}
- name: GOOGLE_GENAI_USE_ENTERPRISE
  value: {{ .Values.google.useEnterprise | quote }}
# Misc
- name: ENV
  value: "prod"
- name: DEPLOYMENT_MODE
  value: "self-hosted"
- name: SERVER_PORT
  value: "8080"
- name: FORWARDED_ALLOW_IPS
  value: "*"
- name: PROJECT_NAME
  value: "backend"
- name: DEVELOPMENT_MODE
  value: "false"
- name: OPENAPI_URL_ENABLED
  value: {{ .Values.backend.openapiEnabled | toString | quote }}
{{- if .Values.backend.rootPath }}
- name: ROOT_PATH
  value: "{{ .Values.backend.rootPath }}"
{{- end }}
- name: CORS_ALLOW_ORIGINS
  value: {{ concat .Values.backend.corsAllowOrigins (include "frontend.corsOrigins" . | fromJsonArray) | toJson | quote }}
{{- if and .Values.clickhouse.enabled .Values.clickhouse.active }}
- name: CLICKHOUSE_ENABLED
  value: "true"
- name: CLICKHOUSE_SERVER
  value: "clickhouse-{{ include "clickhouse.fullname" $ }}"
- name: CLICKHOUSE_MIGRATION_SERVERS
  value: '[{{ range $i, $e := until (.Values.clickhouse.replicas | int) }}{{ if $i }},{{ end }}"chi-{{ include "clickhouse.fullname" $ }}-default-0-{{ $i }}"{{ end }}]'
- name: CLICKHOUSE_DB
  value: {{ .Values.clickhouse.databaseName | quote }}
- name: CLICKHOUSE_USER
  value: {{ .Values.clickhouse.auth.nebulyUser.username | quote }}
- name: CLICKHOUSE_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "clickhouse.authSecretName" . }}
      key: {{ include "clickhouse.nebulyUserPasswordKey" . }}
- name: CLICKHOUSE_INGESTION_BATCH_SIZE
  value: {{ .Values.clickhouse.ingestionBatchSize | quote }}
{{- end }}
# ClickHouse only. These flags have no effect unless ClickHouse is in use.
- name: INTERACTION_REPARTITION_ENABLED
  value: {{ .Values.backend.settings.interactionRepartitionEnabled | quote }}
- name: INTERACTION_REPARTITION_CUTOVER_ENABLED
  value: {{ .Values.backend.settings.interactionRepartitionCutoverEnabled | quote }}
- name: INTERACTION_REPARTITION_DISK_HEADROOM_FACTOR
  value: {{ .Values.backend.settings.interactionRepartitionDiskHeadroomFactor | quote }}
{{- if .Values.loki.enabled }}
- name: LOKI_ENABLED
  value: "true"
- name: LOKI_SERVER
  value: "http://{{ .Release.Name }}-loki-gateway"
{{- end }}
- name: REDIS_ENABLED
  value: {{ .Values.redis.enabled | quote }}
- name: REDIS_HOST
  value: {{ include "redis.fullname" . | quote }}
- name: REDIS_PORT
  value: {{ .Values.redis.service.port | quote }}
- name: REDIS_PASSWORD
  value: {{ .Values.redis.auth.password | quote }}
- name: REDIS_DB
  value: "0"
# Remote Access
- name: REMOTE_ACCESS_ENABLED
  value: {{ .Values.remoteAccess.enabled | quote }}
- name: REMOTE_ACCESS_AGENT_URL
  value: {{ include "remoteAccess.url" . | quote }}
- name: PLATFORM_VERSION
  value: {{ printf "v%s" .Chart.Version | quote }}
- name: APP_URL
  value: {{ .Values.frontend.rootUrl | quote }}
{{- if .Values.slackBot.enabled }}
- name: SLACK_BOT_URL
  value: {{ .Values.slackBot.publicUrl | quote }}
{{- end }}
{{- end -}}