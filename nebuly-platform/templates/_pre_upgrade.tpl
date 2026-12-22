{{/*
Migration Jobs that the pre-upgrade hook creates, in order, after stopping the workloads.
They are not hooks themselves: the hook creates them only when the upgrade needs them. They have
no owner, so that deleting the hook Job of a failed upgrade never kills a migration still running.
*/}}
{{- define "preUpgrade.workerMigrationsName" -}}
{{- printf "%s-%s" .Release.Name "worker-migrations" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "preUpgrade.backendMigrationsName" -}}
{{- printf "%s-%s" .Release.Name "backend-migrations" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "preUpgrade.backendImage" -}}
{{- printf "%s:%s" .Values.backend.image.repository (.Values.backend.image.tag | default .Chart.AppVersion) }}
{{- end }}

{{- define "preUpgrade.workerImage" -}}
{{- printf "%s:%s" .Values.ingestionWorker.image.repository (.Values.ingestionWorker.image.tag | default .Chart.AppVersion) }}
{{- end }}

{{- define "preUpgrade.workerMigrationsJob" -}}
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ include "preUpgrade.workerMigrationsName" . }}
  namespace: {{ include "nebuly-platform.namespace" . }}
  labels:
    {{- include "preUpgrade.migrationLabels" . | nindent 4 }}
spec:
  {{- with include "nebuly-platform.jobTtl" (dict "root" $) }}
  {{- . | nindent 2 }}
  {{- end }}
  # A failed migration fails the upgrade instead of being retried on a partly migrated schema.
  backoffLimit: 0
  activeDeadlineSeconds: {{ .Values.preUpgrade.activeDeadlineSeconds }}
  template:
    metadata:
      {{- with include "nebuly-platform.podAnnotations" (dict "root" $ "values" .Values.ingestionWorker.podAnnotations) }}
      annotations:
        {{- . | nindent 8 }}
      {{- end }}
      labels:
        {{- include "preUpgrade.migrationLabels" . | nindent 8 }}
        {{- with include "nebuly-platform.podLabels" (dict "root" $ "values" .Values.ingestionWorker.podLabels) }}
        {{- . | nindent 8 }}
        {{- end }}
    spec:
      restartPolicy: Never
      serviceAccountName: {{ .Values.serviceAccount.name }}
      {{- with .Values.imagePullSecrets }}
      imagePullSecrets:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      securityContext:
        {{- toYaml .Values.ingestionWorker.podSecurityContext | nindent 8 }}
      containers:
        - name: migrations
          securityContext:
            {{- toYaml .Values.ingestionWorker.securityContext | nindent 12 }}
          image: {{ include "preUpgrade.workerImage" . | quote }}
          imagePullPolicy: {{ .Values.ingestionWorker.image.pullPolicy }}
          command:
            - python
            - entrypoints/entrypoint_pre_start.py
          env:
            {{- include "ingestionWorker.commonEnv" (merge (dict "otelServiceName" "nebuly-ingestion-worker") .) | nindent 12 }}
            {{- include "ingestionWorker.modelProviderEnv" . | nindent 12 }}
          resources:
            {{- toYaml (.Values.preUpgrade.workerMigrations.resources | default .Values.ingestionWorker.resources) | nindent 12 }}
          volumeMounts:
            {{- include "ingestionWorker.volumeMounts" . | nindent 12 }}
      volumes:
        {{- include "ingestionWorker.volumes" . | nindent 8 }}
      {{- with .Values.ingestionWorker.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.ingestionWorker.affinity }}
      affinity:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.ingestionWorker.tolerations }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
{{- end }}

{{- define "preUpgrade.backendMigrationsJob" -}}
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ include "preUpgrade.backendMigrationsName" . }}
  namespace: {{ include "nebuly-platform.namespace" . }}
  labels:
    {{- include "preUpgrade.migrationLabels" . | nindent 4 }}
spec:
  {{- with include "nebuly-platform.jobTtl" (dict "root" $) }}
  {{- . | nindent 2 }}
  {{- end }}
  backoffLimit: 0
  activeDeadlineSeconds: {{ .Values.preUpgrade.activeDeadlineSeconds }}
  template:
    metadata:
      {{- with include "nebuly-platform.podAnnotations" (dict "root" $ "values" .Values.backend.podAnnotations) }}
      annotations:
        {{- . | nindent 8 }}
      {{- end }}
      labels:
        {{- include "preUpgrade.migrationLabels" . | nindent 8 }}
        {{- with include "nebuly-platform.podLabels" (dict "root" $ "values" .Values.backend.podLabels) }}
        {{- . | nindent 8 }}
        {{- end }}
    spec:
      restartPolicy: Never
      serviceAccountName: {{ .Values.serviceAccount.name }}
      {{- with .Values.imagePullSecrets }}
      imagePullSecrets:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      securityContext:
        {{- toYaml .Values.backend.podSecurityContext | nindent 8 }}
      containers:
        - name: migrations
          securityContext:
            {{- toYaml .Values.backend.securityContext | nindent 12 }}
          image: {{ include "preUpgrade.backendImage" . | quote }}
          imagePullPolicy: {{ .Values.backend.image.pullPolicy }}
          command:
            - python
            - -m
            - app.backend_pre_start
          env:
            {{- include "backend.commonEnv" . | nindent 12 }}
          resources:
            {{- toYaml (.Values.preUpgrade.backendMigrations.resources | default .Values.backend.resources) | nindent 12 }}
          {{- with .Values.backend.volumeMounts }}
          volumeMounts:
            {{- toYaml . | nindent 12 }}
          {{- end }}
      {{- with .Values.backend.volumes }}
      volumes:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.backend.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.backend.affinity }}
      affinity:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.backend.tolerations }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
{{- end }}
