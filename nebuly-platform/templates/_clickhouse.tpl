{{- define "clickhouse.fullname" -}}
{{- printf "%s-%s" .Release.Name "clickhouse" | trunc 63 | trimSuffix "-" }}
{{- end -}}

{{/* clickhouse-backup accepts debug, info, warning, and error. */}}
{{- define "clickhouse.backupLogLevel" -}}
{{- $level := .Values.clickhouse.logLevel | lower -}}
{{- if or (eq $level "debug") (eq $level "trace") (eq $level "test") -}}
debug
{{- else if or (eq $level "warning") (eq $level "warn") -}}
warning
{{- else if or (eq $level "error") (eq $level "critical") (eq $level "fatal") (eq $level "none") -}}
error
{{- else -}}
info
{{- end -}}
{{- end -}}

{{- define "clickhouse.backups.azure.env" -}}
- name: REMOTE_STORAGE
  value: "azblob"
- name: AZBLOB_ACCOUNT_KEY
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.clickhouse.backups.azure.existingSecret.name . ) | default (include "clickhouse.fullname" .) }}
      key: {{ .Values.clickhouse.backups.azure.existingSecret.storageAccountKeyKey | default "azure-storage-account-key" }}
- name: AZBLOB_ACCOUNT_NAME
  value: {{ .Values.clickhouse.backups.azure.storageAccountName | quote }}
- name: AZBLOB_CONTAINER
  value: {{ .Values.clickhouse.backups.azure.storageContainerName | quote }}
- name: AZBLOB_PATH
  value: backup/shard-{shard}
{{- end -}}

{{- define "clickhouse.backups.gcp.env" -}}
- name: REMOTE_STORAGE
  value: "gcs"
- name: GCS_BUCKET
  value: {{ .Values.clickhouse.backups.gcp.bucketName | quote }}
- name: GCS_PATH
  value: backup/shard-{shard}
{{- end -}}

{{- define "clickhouse.backups.aws.env" -}}
- name: REMOTE_STORAGE
  value: "s3"
- name: S3_ENDPOINT
  value: {{ .Values.clickhouse.backups.aws.endpointUrl | quote }}
- name: S3_BUCKET
  value: {{ .Values.clickhouse.backups.aws.bucketName | quote }}
- name: S3_REGION
  value: {{ .Values.clickhouse.backups.aws.region | quote }}
- name: S3_ACCESS_KEY
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.clickhouse.backups.aws.existingSecret.name . ) | default (include "clickhouse.fullname" .) }}
      key: {{ .Values.clickhouse.backups.aws.existingSecret.accessKeyIdKey | default "aws-access-key-id" }}
- name: S3_SECRET_KEY
  valueFrom:
    secretKeyRef:
      name: {{ (tpl .Values.clickhouse.backups.aws.existingSecret.name . ) | default (include "clickhouse.fullname" .) }}
      key: {{ .Values.clickhouse.backups.aws.existingSecret.secretAccessKeyKey | default "aws-secret-access-key" }}
- name: S3_PATH
  value: backup/shard-{shard}
{{- end -}}

{{/* Name of the secret holding the passwords of the ClickHouse users. */}}
{{- define "clickhouse.authSecretName" -}}
{{- (tpl .Values.clickhouse.auth.existingSecret.name .) | default (include "clickhouse.fullname" .) -}}
{{- end -}}

{{- define "clickhouse.nebulyUserPasswordKey" -}}
{{- .Values.clickhouse.auth.existingSecret.nebulyUserPasswordKey | default "nebuly-user-password" -}}
{{- end -}}

{{- define "clickhouse.backupsUserPasswordKey" -}}
{{- .Values.clickhouse.auth.existingSecret.backupsUserPasswordKey | default "backups-user-password" -}}
{{- end -}}

{{/* Env var with the password of the ClickHouse backups user. Takes the name of the variable. */}}
{{- define "clickhouse.backupsUserPasswordEnv" -}}
- name: {{ .name }}
  valueFrom:
    secretKeyRef:
      name: {{ include "clickhouse.authSecretName" .root }}
      key: {{ include "clickhouse.backupsUserPasswordKey" .root }}
{{- end -}}
