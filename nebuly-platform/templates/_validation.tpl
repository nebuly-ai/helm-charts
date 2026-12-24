{{/* Compile all validation warnings into a single message and call fail. */}}
{{- define "chart.validateValues" -}}
{{- $messages := list -}}
{{/* Network policies */}}
{{- $messages = append $messages (include "chart.validateValues.networkPolicy.egress" .) -}}
{{- $messages = append $messages (include "chart.validateValues.networkPolicy.keys" (dict "path" "networkPolicy.extraIngress" "rules" .Values.networkPolicy.extraIngress "root" .)) -}}
{{- $messages = append $messages (include "chart.validateValues.networkPolicy.keys" (dict "path" "networkPolicy.egress.externalByComponent" "rules" .Values.networkPolicy.egress.externalByComponent "root" .)) -}}
{{/* Frontend */}}
{{- $messages = append $messages (include "chart.validateValues.frontend.rootUrl" .) -}}
{{- $messages = append $messages (include "chart.validateValues.frontend.backendApiUrl" .) -}}
{{- $messages = append $messages (include "chart.validateValues.frontend.authApiUrl" .) -}}
{{/* Backend */}}
{{- $messages = append $messages (include "chart.validateValues.backend.multiTenancy" .) -}}
{{- $messages = append $messages (include "chart.validateValues.backend.scheduler.replicaCount" .) -}}
{{- $messages = append $messages (include "chart.validateValues.backend.commonAlembicTable" .) -}}
{{- $messages = append $messages (include "chart.validateValues.backend.langfuseTrustedHosts" .) -}}
{{/* Full Processing */}}
{{- $messages = append $messages (include "chart.validateValues.fullProcessing.replicaCount" .) -}}
{{/* Auth Service */}}
{{- $messages = append $messages (include "chart.validateValues.auth.postgresServer" .) -}}
{{- $messages = append $messages (include "chart.validateValues.auth.postgresUser" .) -}}
{{- $messages = append $messages (include "chart.validateValues.auth.postgresPassword" .) -}}
{{- $messages = append $messages (include "chart.validateValues.auth.loginModes" .) -}}
{{- $messages = append $messages (include "chart.validateValues.auth.microsoft" .) -}}
{{- $messages = append $messages (include "chart.validateValues.auth.google" .) -}}
{{- $messages = append $messages (include "chart.validateValues.auth.okta" .) -}}
{{- if .Values.auth.ldap.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.auth.ldap" .) -}}
{{- end -}}
{{/* Analytic DB */}}
{{- $messages = append $messages (include "chart.validateValues.analyticDatabase.server" .) -}}
{{- $messages = append $messages (include "chart.validateValues.analyticDatabase.name" .) -}}
{{- $messages = append $messages (include "chart.validateValues.analyticDatabase.user" .) -}}
{{- $messages = append $messages (include "chart.validateValues.analyticDatabase.password" .) -}}
{{/* External Kafka */}}
{{- if .Values.kafka.external -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.bootstrapServers" .) -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.saslMechanism" .) -}}
{{- if eq .Values.kafka.saslMechanism "PLAIN" -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.saslUsername" .) -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.saslPassword" .) -}}
{{- end -}}
{{- if eq .Values.kafka.saslMechanism "GSSAPI" -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.krb5Config" .) -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.saslGssapiKeytab" .) -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.saslGssapiService" .) -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.saslGssapiPrincipal" .) -}}
{{- end -}}
{{- $messages = append $messages (include "chart.validateValues.kafka.externalWithStrimzi" .) -}}
{{- end -}}
{{/* Bootstrap charts */}}
{{- $messages = append $messages (include "chart.validateValues.bootstrap" .) -}}
{{/* Jobs */}}
{{- $messages = append $messages (include "chart.validateValues.preUpgrade.activeDeadlineSeconds" .) -}}
{{- $messages = append $messages (include "chart.validateValues.jobSettings" (dict "path" "jobDefaults" "settings" .Values.jobDefaults)) -}}
{{- $messages = append $messages (include "chart.validateValues.jobSettings" (dict "path" "primaryProcessing.cronJob" "settings" .Values.primaryProcessing.cronJob)) -}}
{{- $messages = append $messages (include "chart.validateValues.jobSettings" (dict "path" "monitoring.cronJob" "settings" .Values.monitoring.cronJob)) -}}
{{- $messages = append $messages (include "chart.validateValues.jobSettings" (dict "path" "clickhouse.backups.cronJob" "settings" .Values.clickhouse.backups.cronJob)) -}}
{{/* Azure OpenAI */}}
{{- $messages = append $messages (include "chart.validateValues.apiModelProvider" .) -}}
{{- if .Values.openAi.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.openAi.endpoint" .) -}}
{{- $messages = append $messages (include "chart.validateValues.openAi.tier1ModelDeployment" .) -}}
{{- $messages = append $messages (include "chart.validateValues.openAi.tier2ModelDeployment" .) -}}
{{- $messages = append $messages (include "chart.validateValues.openAi.tier3ModelDeployment" .) -}}
{{- end -}}
{{- if .Values.google.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.google.project" .) -}}
{{- $messages = append $messages (include "chart.validateValues.google.location" .) -}}
{{- $messages = append $messages (include "chart.validateValues.google.tier1ModelDeployment" .) -}}
{{- $messages = append $messages (include "chart.validateValues.google.tier2ModelDeployment" .) -}}
{{- $messages = append $messages (include "chart.validateValues.google.tier3ModelDeployment" .) -}}
{{- end -}}
{{/* Ingestion Worker*/}}
{{- $messages = append $messages (include "chart.validateValues.primaryProcessing.modelsCache" .) -}}
{{/* AI Models */}}
{{- $messages = append $messages (include "chart.validateValues.aiModels.registry" .) -}}
{{- if .Values.aiModels.sync.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.aiModels.sync.source.clientId" .) -}}
{{- $messages = append $messages (include "chart.validateValues.aiModels.sync.source.clientSecret" .) -}}
{{- end -}}
{{/* Interactions Access Control */}}
{{- if .Values.interactionsAccessControl.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.interactionsAccessControl.mode" .) -}}
{{- end -}}
{{/* Generate DB Events */}}
{{- if .Values.ingestion.generateDbEvents.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.ingestion.generateDbEvents" .) -}}
{{- end -}}
{{/* Slack Bot */}}
{{- if .Values.slackBot.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.slackBot.credentials" .) -}}
{{- $messages = append $messages (include "chart.validateValues.slackBot.publicUrl" .) -}}
{{- $messages = append $messages (include "chart.validateValues.slackBot.authorizationServer" .) -}}
{{- end -}}
{{/* ClickHouse */}}
{{- if .Values.clickhouse.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.clickhouse.replicas" .) -}}
{{- $messages = append $messages (include "chart.validateValues.clickhouse.operatorCredentials" .) -}}
{{- if .Values.clickhouse.backups.enabled -}}
{{- $messages = append $messages (include "chart.validateValues.clickhouse.backups.remoteStorage" .) -}}
{{- if eq .Values.clickhouse.backups.remoteStorage "aws_s3" -}}
{{- $messages = append $messages (include "chart.validateValues.clickhouse.backups.aws_s3" .) -}}
{{- else if eq .Values.clickhouse.backups.remoteStorage "gcp_bucket" -}}
{{- $messages = append $messages (include "chart.validateValues.clickhouse.backups.gcp_bucket" .) -}}
{{- else if eq .Values.clickhouse.backups.remoteStorage "azure_storage" -}}
{{- $messages = append $messages (include "chart.validateValues.clickhouse.backups.azure_storage" .) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- $messages = without $messages "" -}}
{{- $message := join "\n" $messages -}}


{{- if $message -}}
{{- printf "\nValues validation:\n%s" $message | fail -}}
{{- end -}}
{{- end -}}

{{/*
Returns "true" if the given string is an http(s) or ws(s) URL, otherwise "".
Single-label hosts (e.g. in-cluster service names like "backend") are allowed.
Usage: {{ include "chart.validateValues.isUrl" .Values.some.url }}
*/}}
{{- define "chart.validateValues.isUrl" -}}
{{- if regexMatch "^(https?|wss?)://[a-zA-Z0-9-]+(\\.[a-zA-Z0-9-]+)*(:[0-9]+)?(/.*)?$" . -}}
true
{{- end -}}
{{- end -}}

{{/* Auth Service validation. */}}
{{- define "chart.validateValues.auth.postgresServer" -}}
{{- if empty .Values.auth.postgresServer  -}}
values: auth.postgresServer
  `postgresServer` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{/* Network policies validation. */}}
{{- define "chart.validateValues.networkPolicy.egress" -}}
{{- if and .Values.networkPolicy.egress.enabled (not .Values.networkPolicy.enabled) -}}
values: networkPolicy.egress.enabled
  `egress.enabled` requires `networkPolicy.enabled` to be true
{{- end -}}
{{- if and .Values.networkPolicy.egress.enabled (not .Values.networkPolicy.egress.external) (not .Values.networkPolicy.egress.externalByComponent) }}
values: networkPolicy.egress.external
  `egress.enabled` requires the allowed external destinations in `egress.external` or `egress.externalByComponent`
{{- end -}}
{{- end -}}

{{/* An unknown key would be ignored. Params: path, rules, root. */}}
{{- define "chart.validateValues.networkPolicy.keys" -}}
{{- $keys := keys (include "networkPolicy.keys" .root | fromYaml) | sortAlpha -}}
{{- $path := .path -}}
{{- range $key, $_ := .rules -}}
{{- if not (has $key $keys) }}
values: {{ $path }}
  unknown component "{{ $key }}". Allowed values: {{ join ", " $keys }}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.auth.loginModes" -}}
{{- $modes := include "frontend.loginModes" . | fromJsonArray -}}
{{- if empty $modes -}}
values: auth.loginModes
  `loginModes` is required and should contain at least one login mode
{{- end -}}
{{- range $modes -}}
{{- if not (has . (list "password" "microsoft" "okta" "google")) }}
values: auth.loginModes
  `loginModes` contains an unknown login mode "{{ . }}". Allowed values: password, microsoft, okta, google
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.auth.microsoft" -}}
{{- if and (not .Values.auth.microsoft.enabled) (has "microsoft" (include "frontend.loginModes" . | fromJsonArray)) -}}
values: auth.loginModes
  `loginModes` cannot contain "microsoft" when `auth.microsoft.enabled` is false
{{- end -}}
{{- if and (.Values.auth.microsoft.enabled) (empty .Values.auth.microsoft.redirectUri) }}
values: auth.microsoft.redirectUri
  `redirectUri` is required when `auth.microsoft.enabled` is true
{{- end -}}
{{- if and (.Values.auth.microsoft.enabled) (empty .Values.auth.microsoft.tenantId) }}
values: auth.microsoft.tenantId
  `tenantId` is required when `auth.microsoft.enabled` is true
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.auth.google" -}}
{{- if and (not .Values.auth.google.enabled) (has "google" (include "frontend.loginModes" . | fromJsonArray)) -}}
values: auth.loginModes
  `loginModes` cannot contain "google" when `auth.google.enabled` is false
{{- end -}}
{{- if and (.Values.auth.google.enabled) (empty .Values.auth.google.roleMapping) -}}
values: auth.google.roleMapping
  `roleMapping` is required when `auth.google.enabled` is true
{{- end -}}
{{- if and (.Values.auth.google.enabled) (empty .Values.auth.google.redirectUri) }}
values: auth.google.redirectUri
  `redirectUri` is required when `auth.google.enabled` is true
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.auth.okta" -}}
{{- if and (not .Values.auth.okta.enabled) (has "okta" (include "frontend.loginModes" . | fromJsonArray)) -}}
values: auth.loginModes
  `loginModes` cannot contain "okta" when `auth.okta.enabled` is false
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.auth.ldap" -}}
{{- if empty .Values.auth.ldap.searchBase }}
values: auth.ldap.searchBase
  `searchBase` is required and should be a non-empty string
{{- end -}}
{{- if empty .Values.auth.ldap.roleMapping }}
values: auth.ldap.roleMapping
  `roleMapping` is required and should be a non-empty string
{{- end -}}
{{- if empty .Values.auth.ldap.groupObjectClass }}
values: auth.ldap.groupObjectClass
  `groupObjectClass` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.auth.postgresPassword" -}}
{{- if and (empty .Values.auth.postgresPassword) (empty .Values.auth.existingSecret.name) }}
values: auth.postgresPassword
  `postgresPassword` is required when not using an existing secret and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.auth.postgresUser" -}}
{{- if and (empty .Values.auth.postgresUser) (empty .Values.auth.existingSecret.name) -}}
values: auth.postgresUser
  `postgresUser` is required when not using an existing secret and should be a non-empty string
{{- end -}}
{{- end -}}

{{/* Analytic DB validation. */}}
{{- define "chart.validateValues.analyticDatabase.server" -}}
{{- if empty .Values.analyticDatabase.server  -}}
values: analyticDatabase.server
  `server` is required and should be a non-empty string
{{- end -}}
{{- end -}}
{{- define "chart.validateValues.analyticDatabase.name" -}}
{{- if empty .Values.analyticDatabase.name  -}}
values: analyticDatabase.name
  `name` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.analyticDatabase.user" -}}
{{- if and (empty .Values.analyticDatabase.user) (empty .Values.analyticDatabase.existingSecret.name)  -}}
values: analyticDatabase.user
  `user` is required when not using an existing secret and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.analyticDatabase.password" -}}
{{- if and (empty .Values.analyticDatabase.password) (empty .Values.analyticDatabase.existingSecret.name)  -}}
values: analyticDatabase.password
  `password` is required when not using an existing secret and should be a non-empty string
{{- end -}}
{{- end -}}

{{/* External Kafka Validation. */}}
{{- define "chart.validateValues.kafka.bootstrapServers" -}}
{{- if empty .Values.kafka.bootstrapServers  -}}
values: kafka.bootstrapServers
  `bootstrapServers` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.kafka.saslMechanism" -}}
{{- if not (has .Values.kafka.saslMechanism (list "PLAIN" "GSSAPI" "SCRAM-SHA-512")) -}}
values: kafka.saslMechanism
    `saslMechanism` should be one of the following values: PLAIN, GSSAPI, SCRAM-SHA-512
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.kafka.saslUsername" -}}
{{- if and (empty .Values.kafka.saslUsername) (empty .Values.kafka.existingSecret.name) -}}
values: kafka.saslUsername
  `saslUsername` is required when not using an existent secret and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.kafka.saslPassword" -}}
{{- if and (empty .Values.kafka.saslPassword) (empty .Values.kafka.existingSecret.name) -}}
values: kafka.saslPassword
  `saslPassword` is required when not using an existing secret and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.kafka.saslGssapiService" -}}
{{- if empty .Values.kafka.saslGssapiServiceName -}}
values: kafka.saslGssapiServiceName
  `saslGssapiServiceName` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.kafka.saslGssapiPrincipal" -}}
{{- if empty .Values.kafka.saslGssapiKerberosPrincipal -}}
values: kafka.saslGssapiKerberosPrincipal
  `saslGssapiKerberosPrincipal` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.kafka.krb5Config" -}}
{{- if empty .Values.kafka.krb5Config -}}
values: kafka.krb5Config
  `krb5Config` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.kafka.saslGssapiKeytab" -}}
{{- if empty .Values.kafka.existingSecret.saslGssapiKerberosKeytabKey -}}
values: kafka.existingSecret.saslGssapiKerberosKeytabKey
  `saslGssapiKerberosKeytabKey` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.apiModelProvider" -}}
{{- if and .Values.openAi.enabled .Values.google.enabled -}}
values: openAi.enabled / google.enabled
  exactly one of `openAi.enabled` or `google.enabled` must be true
{{- end -}}
{{- if and (not .Values.openAi.enabled) (not .Values.google.enabled) -}}
values: openAi.enabled / google.enabled
  one of `openAi.enabled` or `google.enabled` must be true
{{- end -}}
{{- end -}}

{{/* Azure OpenAI . */}}
{{- define "chart.validateValues.openAi.endpoint" -}}
{{- if empty .Values.openAi.endpoint  -}}
values: openAi.endpoint
  `endpoint` is required and should be a non-empty string
{{- else -}}
{{- if not (include "chart.validateValues.isUrl" .Values.openAi.endpoint) -}}
values: openAi.endpoint
  `endpoint` should be a valid URL.
{{- end -}}
{{- end -}}
{{- end -}}
{{- define "chart.validateValues.openAi.tier1ModelDeployment" -}}
{{- if empty .Values.openAi.tier1ModelDeployment  -}}
values: openAi.tier1ModelDeployment
  `tier1ModelDeployment` is required and should be a non-empty string
{{- end -}}
{{- end -}}
{{- define "chart.validateValues.openAi.tier2ModelDeployment" -}}
{{- if empty .Values.openAi.tier2ModelDeployment  -}}
values: openAi.tier2ModelDeployment
  `tier2ModelDeployment` is required and should be a non-empty string
{{- end -}}
{{- end -}}
{{- define "chart.validateValues.openAi.tier3ModelDeployment" -}}
{{- if empty .Values.openAi.tier3ModelDeployment  -}}
values: openAi.tier3ModelDeployment
  `tier3ModelDeployment` is required and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.google.project" -}}
{{- if empty .Values.google.project -}}
values: google.project
  `project` is required when `google.enabled` is true
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.google.location" -}}
{{- if empty .Values.google.location -}}
values: google.location
  `location` is required when `google.enabled` is true
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.google.tier1ModelDeployment" -}}
{{- if empty .Values.google.tier1ModelDeployment -}}
values: google.tier1ModelDeployment
  `tier1ModelDeployment` is required when `google.enabled` is true
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.google.tier2ModelDeployment" -}}
{{- if empty .Values.google.tier2ModelDeployment -}}
values: google.tier2ModelDeployment
  `tier2ModelDeployment` is required when `google.enabled` is true
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.google.tier3ModelDeployment" -}}
{{- if empty .Values.google.tier3ModelDeployment -}}
values: google.tier3ModelDeployment
  `tier3ModelDeployment` is required when `google.enabled` is true
{{- end -}}
{{- end -}}

{{/* Frontend validation. */}}
{{/* `rootUrl` is optional (required only by the Slack bot, see below), but must be a URL when set. */}}
{{- define "chart.validateValues.frontend.rootUrl" -}}
{{- if and .Values.frontend.rootUrl (not (include "chart.validateValues.isUrl" .Values.frontend.rootUrl)) -}}
values: frontend.rootUrl
  `rootUrl` should be a valid URL.
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.frontend.backendApiUrl" -}}
{{- if empty .Values.frontend.backendApiUrl -}}
values: frontend.backendApiUrl
  `backendApiUrl` is required and should be a non-empty string.
{{- else -}}
{{- if not (include "chart.validateValues.isUrl" .Values.frontend.backendApiUrl) -}}
values: frontend.backendApiUrl
  `backendApiUrl` should be a valid URL.
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.frontend.authApiUrl" -}}
{{- if empty .Values.frontend.authApiUrl -}}
values: frontend.authApiUrl
  `authApiUrl` is required and should be a non-empty string.
{{- else -}}
{{- if not (include "chart.validateValues.isUrl" .Values.frontend.authApiUrl) -}}
values: frontend.authApiUrl
  `authApiUrl` should be a valid URL.
{{- end -}}
{{- end -}}
{{- end -}}


{{/* Ingestion Worker validation. */}}
{{- define "chart.validateValues.primaryProcessing.modelsCache" -}}
{{- if and (empty .Values.primaryProcessing.modelsCache.storageClassName) (.Values.primaryProcessing.modelsCache.enabled) -}}
values: primaryProcessing.modelsCache.storageClassName
  `storageClassName` is required and should be a non-empty string
{{- end -}}
{{- end -}}


{{/* AI Models validation. */}}
{{- define "chart.validateValues.aiModels.registry" -}}
{{- if empty .Values.aiModels.registry -}}
values: aiModels.registry
  `registry` is required and should be one of the following values: aws_s3, azure_ml, azure_storage, gcp_bucket
{{- else if not (has .Values.aiModels.registry (list "aws_s3" "azure_ml" "azure_storage" "gcp_bucket")) -}}
values: aiModels.registry
  `registry` should be one of the following values: aws_s3, azure_ml, azure_storage, gcp_bucket
{{- end -}}
{{- end -}}
{{- define "chart.validateValues.aiModels.sync.source.clientId" -}}
{{- if and (empty .Values.aiModels.sync.source.clientId) (empty .Values.aiModels.sync.source.existingSecret.clientIdKey) -}}
values: aiModels.sync.source.clientId
  `clientId` is required when not using an existing secret and should be a non-empty string
{{- end -}}
{{- end -}}
{{- define "chart.validateValues.aiModels.sync.source.clientSecret" -}}
{{- if and (empty .Values.aiModels.sync.source.clientSecret) (empty .Values.aiModels.sync.source.existingSecret.clientSecretKey) -}}
values: aiModels.sync.source.clientSecret
  `clientSecret` is required when not using an existing secret and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.backend.multiTenancy" -}}
{{- if not (has .Values.backend.settings.multiTenancyMode (list "dynamic_schema" "static_schema")) -}}
values: backend.settings.multiTenancyMode
  `multiTenancyMode` should be one of the following values: dynamic_schema, static_schema
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.backend.commonAlembicTable" -}}
{{- $table := .Values.backend.settings.commonAlembicTable -}}
{{- $backendTable := .Values.backend.settings.alembicTable | default "alembic_version" -}}
{{- $workerTable := .Values.ingestionWorker.settings.alembicTable | default "alembic_version" -}}
{{- if or (empty $table) (eq $table $backendTable) (eq $table $workerTable) -}}
values: backend.settings.commonAlembicTable
  `commonAlembicTable` is required and must differ from the backend and ingestion worker alembic tables ({{ $backendTable }}, {{ $workerTable }})
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.backend.langfuseTrustedHosts" -}}
{{- $invalid := list -}}
{{- range $host := .Values.backend.settings.langfuseTrustedHosts -}}
{{- /* A slash means a URL, and a single colon a port: IPv6 addresses have more. */ -}}
{{- if or (contains "/" $host) (regexMatch "^[^:]*:[^:]*$" $host) -}}
{{- $invalid = append $invalid $host -}}
{{- end -}}
{{- end -}}
{{- if $invalid -}}
values: backend.settings.langfuseTrustedHosts
  `langfuseTrustedHosts` must contain host names only, without scheme, port or path: {{ join ", " $invalid }}
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.backend.scheduler.replicaCount" -}}
{{- if gt (int .Values.backend.scheduler.replicaCount) 1 -}}
values: backend.scheduler.replicaCount
  `replicaCount` must be 0 or 1
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.preUpgrade.activeDeadlineSeconds" -}}
{{- if .Values.preUpgrade.enabled -}}
{{- $value := .Values.preUpgrade.activeDeadlineSeconds -}}
{{- $valid := false -}}
{{- if kindIs "float64" $value -}}
{{- $valid = and (ge $value 1.0) (eq $value (float64 (int64 $value))) -}}
{{- else if or (kindIs "int" $value) (kindIs "int64" $value) -}}
{{- $valid = ge (int64 $value) 1 -}}
{{- end -}}
{{- if not $valid }}
values: preUpgrade.activeDeadlineSeconds
  `activeDeadlineSeconds` should be a positive integer number of seconds
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.fullProcessing.replicaCount" -}}
{{- if gt (int .Values.fullProcessing.replicaCount) 1 -}}
values: fullProcessing.replicaCount
  `replicaCount` must be 0 or 1
{{- end -}}
{{- end -}}


{{/* Interactions access control validation. */}}
{{- define "chart.validateValues.interactionsAccessControl.mode" -}}
{{- if not (has .Values.interactionsAccessControl.openDetailsMode (list "disabled" "reason")) -}}
values: interactionsAccessControl.mode
  `mode` should be one of the following values: disabled, reason
{{- end -}}
{{- end -}}

{{/* Generate DB Events validation. */}}
{{- define "chart.validateValues.ingestion.generateDbEvents" -}}
{{- if empty .Values.ingestion.generateDbEvents.tenant -}}
values: ingestion.generateDbEvents.tenant
  `tenant` is required when `ingestion.generateDbEvents.enabled` is true
{{- end -}}
{{- if empty .Values.ingestion.generateDbEvents.startDate -}}
values: ingestion.generateDbEvents.startDate
  `startDate` is required when `ingestion.generateDbEvents.enabled` is true
{{- end -}}
{{- if empty .Values.ingestion.generateDbEvents.endDate -}}
values: ingestion.generateDbEvents.endDate
  `endDate` is required when `ingestion.generateDbEvents.enabled` is true
{{- end -}}
{{- end -}}

{{/* ClickHouse validation. */}}
{{- define "chart.validateValues.clickhouse.replicas" -}}
{{- if and (gt (int .Values.clickhouse.replicas) 1) (not .Values.clickhouse.keeper.enabled) -}}
values: clickhouse.replicas
  `replicas` should be 1 when `clickhouse.keeper.enabled` is false
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.clickhouse.operatorCredentials" -}}
{{- $secret := (index .Values "altinity-clickhouse-operator").secret -}}
{{- if and .Values.clickhouse.operatorCredentials.createSecret (or (empty $secret.username) (empty $secret.password)) -}}
values: altinity-clickhouse-operator.secret
  `username` and `password` are required when `clickhouse.operatorCredentials.createSecret` is true
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.clickhouse.backups.remoteStorage" -}}
{{- if empty .Values.clickhouse.backups.remoteStorage  -}}
values: clickhouse.backups.remoteStorage
  `remoteStorage` is required when backups is enabled, and should be a non-empty string
{{- else if not (has .Values.clickhouse.backups.remoteStorage (list "aws_s3" "azure_storage" "gcp_bucket")) -}}
values: clickhouse.backups.remoteStorage
  `remoteStorage` should be one of the following values: aws_s3, azure_storage, gcp_bucket
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.slackBot.credentials" -}}
{{- if and (empty .Values.slackBot.existingSecret.name) (empty .Values.slackBot.encryptionKey) -}}
values: slackBot.encryptionKey
  `encryptionKey` is required when `slackBot.enabled` is true and `slackBot.existingSecret.name` is empty. `clientId`, `clientSecret`, and `appToken` are optional and can be configured in the UI.
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.slackBot.publicUrl" -}}
{{- if empty .Values.slackBot.publicUrl -}}
values: slackBot.publicUrl
  `publicUrl` is required when `slackBot.enabled` is true. Slack and the backend use it to reach the bot.
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.slackBot.authorizationServer" -}}
{{- if empty .Values.frontend.rootUrl -}}
values: frontend.rootUrl
  `frontend.rootUrl` is required when `slackBot.enabled` is true. OAuth discovery is served on the frontend host.
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.clickhouse.backups.aws_s3" -}}
{{- if empty .Values.clickhouse.backups.aws.region  -}}
values: clickhouse.backups.aws.region
  `region` is required when remoteStorage is aws_s3, and should be a non-empty string
{{- end -}}
{{- if empty .Values.clickhouse.backups.aws.bucketName  -}}
values: clickhouse.backups.aws.bucketName
  `bucketName` is required when remoteStorage is aws_s3, and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.clickhouse.backups.gcp_bucket" -}}
{{- if empty .Values.clickhouse.backups.gcp.bucketName -}}
values: clickhouse.backups.gcp.bucketName
  `bucketName` is required when remoteStorage is gcp_bucket, and should be a non-empty string
{{- end -}}
{{- end -}}

{{- define "chart.validateValues.clickhouse.backups.azure_storage" -}}
{{- if empty .Values.clickhouse.backups.azure.storageAccountName -}}
values: clickhouse.backups.azure.storageAccountName
  `storageAccountName` is required when remoteStorage is azure_storage, and should be a non-empty string
{{- end -}}
{{- if empty .Values.clickhouse.backups.azure.storageContainerName }}
values: clickhouse.backups.azure.storageContainerName
  `storageContainerName` is required when remoteStorage is azure_storage, and should be a non-empty string
{{- end -}}
{{- if and (empty .Values.clickhouse.backups.azure.storageAccountKey) (empty .Values.clickhouse.backups.azure.existingSecret.name) }}
values: clickhouse.backups.azure.storageAccountKey
  `storageAccountKey` is required when remoteStorage is azure_storage and `clickhouse.backups.azure.existingSecret.name` is empty
{{- end -}}
{{- end -}}

{{/* Kafka: the Strimzi operator is only used by the chart-managed Kafka cluster. */}}
{{- define "chart.validateValues.kafka.externalWithStrimzi" -}}
{{- if .Values.strimzi.enabled -}}
values: kafka.external / strimzi.enabled
  `strimzi.enabled` should be false when `kafka.external` is true: the Strimzi operator is only used by the Kafka cluster deployed by this chart
{{- end -}}
{{- end -}}

{{/* Bootstrap charts: each one targets a single cloud provider. */}}
{{- define "chart.validateValues.bootstrap" -}}
{{- $enabled := list -}}
{{- range $chart := list "bootstrap-aws" "bootstrap-azure" "bootstrap-gcp" -}}
{{- if (index $.Values $chart).enabled -}}
{{- $enabled = append $enabled $chart -}}
{{- end -}}
{{- end -}}
{{- if gt (len $enabled) 1 -}}
values: {{ join ".enabled / " $enabled }}.enabled
  only one bootstrap chart can be enabled, but {{ join ", " $enabled }} are enabled
{{- end -}}
{{- end -}}


{{/* Jobs: concurrencyPolicy is a CronJob policy, the other settings are non-negative integers. */}}
{{- define "chart.validateValues.jobSettings" -}}
{{- $settings := .settings | default dict -}}
{{- $policy := toString ($settings.concurrencyPolicy | default "") -}}
{{- if not (has $policy (list "" "Allow" "Forbid" "Replace")) }}
values: {{ .path }}.concurrencyPolicy
  `concurrencyPolicy` should be one of Allow, Forbid or Replace, or empty
{{- end -}}
{{- range $key := list "successfulJobsHistoryLimit" "failedJobsHistoryLimit" "ttlSecondsAfterFinished" -}}
{{- $value := index $settings $key -}}
{{- if and (not (kindIs "invalid" $value)) (ne (toString $value) "") -}}
{{- $valid := false -}}
{{- if kindIs "float64" $value -}}
{{- $valid = and (ge $value 0.0) (eq $value (float64 (int64 $value))) -}}
{{- else if or (kindIs "int" $value) (kindIs "int64" $value) -}}
{{- $valid = ge (int64 $value) 0 -}}
{{- end -}}
{{- if not $valid }}
values: {{ $.path }}.{{ $key }}
  `{{ $key }}` should be a non-negative integer, or null
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
