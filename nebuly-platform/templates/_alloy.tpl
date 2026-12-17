{{/*
*********************************************************************
* Alloy
*********************************************************************
*/}}
{{- define "alloy.labels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: alloy
{{- end }}

{{- define "alloy.selectorLabels" -}}
{{- include "nebuly-platform.selectorLabels" . }}
app.kubernetes.io/component: alloy
{{- end }}

{{- define "alloy.fullname" -}}
{{- printf "%s-%s" .Release.Name "alloy" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Returns "true" if the logs are sent to Nebuly. The deprecated
telemetry.promtail.sendLogs is still honored.
*/}}
{{- define "alloy.sendLogs" -}}
{{- $promtail := .Values.telemetry.promtail | default dict -}}
{{- if or .Values.telemetry.alloy.sendLogs (dig "sendLogs" false $promtail) -}}
true
{{- end -}}
{{- end }}

{{/*
Returns "true" if Alloy is deployed: telemetry and Alloy are enabled, the
deprecated telemetry.promtail.enabled is not false, and the logs have at
least one destination (the in-cluster Loki or Nebuly).
*/}}
{{- define "alloy.enabled" -}}
{{- $promtail := .Values.telemetry.promtail | default dict -}}
{{- $hasDestination := or .Values.loki.enabled (include "alloy.sendLogs" .) -}}
{{- if and .Values.telemetry.enabled .Values.telemetry.alloy.enabled (dig "enabled" true $promtail) $hasDestination -}}
true
{{- end -}}
{{- end }}

{{/*
Environment variables with the telemetry tenant and API key. They are
optional, so Alloy also starts on installs without telemetry credentials.
*/}}
{{- define "alloy.telemetryEnv" -}}
{{- $useValues := and (not (empty .Values.telemetry.tenant)) (not (empty .Values.telemetry.apiKey)) -}}
{{- $name := ternary "nebuly-telemetry" (tpl .Values.telemetry.existingSecret.name .) $useValues -}}
- name: TELEMETRY_TENANT
  valueFrom:
    secretKeyRef:
      name: {{ $name }}
      key: {{ ternary "telemetry-tenant" .Values.telemetry.existingSecret.tenantKey $useValues }}
      optional: true
- name: TELEMETRY_API_KEY
  valueFrom:
    secretKeyRef:
      name: {{ $name }}
      key: {{ ternary "telemetry-api-key" .Values.telemetry.existingSecret.apiKeyKey $useValues }}
      optional: true
{{- end }}

{{/*
Alloy configuration. Converted from the former Promtail configuration with
`alloy convert --source-format=promtail`: the labels are the same, since the
backend log export queries Loki by `namespace` and `job`.
*/}}
{{- define "alloy.config" }}
// Collects the logs of the platform pods running on this node.
discovery.kubernetes "pod_logs" {
  role = "pod"

  selectors {
    role  = "pod"
    field = "spec.nodeName=" + coalesce(sys.env("HOSTNAME"), constants.hostname)
  }
  {{- if .Values.telemetry.alloy.rbac.namespaced }}

  // Namespaced RBAC: Alloy can only list the pods of the release namespace.
  namespaces {
    names = [{{ include "nebuly-platform.namespace" . | quote }}]
  }
  {{- end }}
}

discovery.relabel "pod_logs" {
  targets = discovery.kubernetes.pod_logs.targets

  rule {
    target_label = "platform_nebuly_com_hosting"
    replacement  = sys.env("TELEMETRY_TENANT")
  }

  rule {
    target_label = "cluster"
    replacement  = sys.env("TELEMETRY_TENANT")
  }

  // Collect only logs from nebuly-platform pods.
  rule {
    source_labels = ["__meta_kubernetes_pod_label_app_kubernetes_io_part_of"]
    regex         = {{ printf "%s|strimzi-%s.*" .Chart.Name .Release.Name | quote }}
    action        = "keep"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_node_name"]
    target_label  = "node_name"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_label_app_kubernetes_io_name"]
    target_label  = "app_kubernetes_io_name"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_label_batch_kubernetes_io_job_name"]
    target_label  = "batch_kubernetes_io_job_name"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_label_app_kubernetes_io_component"]
    target_label  = "app_kubernetes_io_component"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_label_environment"]
    target_label  = "environment"
  }

  rule {
    source_labels = ["__meta_kubernetes_namespace", "__meta_kubernetes_pod_name"]
    separator     = "/"
    target_label  = "job"
  }

  rule {
    source_labels = ["__meta_kubernetes_namespace"]
    target_label  = "namespace"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_name"]
    target_label  = "pod"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_container_name"]
    target_label  = "container"
  }

  rule {
    source_labels = ["__meta_kubernetes_pod_uid", "__meta_kubernetes_pod_container_name"]
    separator     = "/"
    target_label  = "__path__"
    replacement   = "/var/log/pods/*$1/*.log"
  }
}

loki.source.file "pod_logs" {
  targets    = discovery.relabel.pod_logs.output
  forward_to = [loki.process.pod_logs.receiver]

  file_match {
    enabled = true
  }
}

loki.process "pod_logs" {
  {{- $receivers := list }}
  {{- if .Values.loki.enabled }}
  {{- $receivers = append $receivers "loki.write.local.receiver" }}
  {{- end }}
  {{- if include "alloy.sendLogs" . }}
  {{- $receivers = append $receivers "loki.write.nebuly.receiver" }}
  {{- end }}
  forward_to = [{{ join ", " $receivers }}]

  stage.cri { }
}
{{- if .Values.loki.enabled }}

loki.write "local" {
  endpoint {
    url = "http://{{ include "loki.fullname" . }}-gateway/loki/api/v1/push"
  }
}
{{- end }}
{{- if include "alloy.sendLogs" . }}

loki.write "nebuly" {
  endpoint {
    url = "https://loki.monitor.nebuly.com/loki/api/v1/push"

    basic_auth {
      username = sys.env("TELEMETRY_TENANT")
      password = sys.env("TELEMETRY_API_KEY")
    }
    {{- if .Values.telemetry.proxyUrl }}

    proxy_url = {{ .Values.telemetry.proxyUrl | quote }}

    tls_config {
      insecure_skip_verify = true
    }
    {{- end }}
  }
}
{{- end }}
{{- end }}
