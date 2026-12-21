{{/*
NetworkPolicies of the platform (networkPolicy.enabled).

Every component gets one policy that selects its pods and lists who may reach them. Pods not
listed are denied by the default-deny policy, which selects every pod of the release (the
chart's selector labels, so the OpenTelemetry collector and Loki, which carry their own
`app.kubernetes.io/name`, are not selected). ClickHouse and ClickHouse Keeper pods are created
by the Altinity operator and carry its labels, so their policies select them by those.
*/}}

{{/*
Components of the release, by `app.kubernetes.io/component`, that use each data store.
Job pods have separate identities so Services do not select them.
*/}}
{{- define "networkPolicy.redisClients" -}}
- nebuly-backend
- nebuly-backend-scheduler
{{- end -}}

{{- define "networkPolicy.clickhouseClients" -}}
- nebuly-backend
- nebuly-backend-scheduler
- nebuly-clickhouse-cleanup
- nebuly-ingestion-worker
- nebuly-processing-jobs
- nebuly-full-processing
- nebuly-monitoring
- nebuly-remote-access
{{- end -}}

{{- define "networkPolicy.kafkaClients" -}}
- nebuly-event-ingestion
- nebuly-ingestion-worker
- nebuly-processing-jobs
- nebuly-full-processing
- nebuly-monitoring
{{- end -}}

{{/*
Peer that matches every pod of the release.
*/}}
{{- define "networkPolicy.releasePeer" -}}
podSelector:
  matchLabels:
    {{- include "nebuly-platform.selectorLabels" . | nindent 4 }}
{{- end -}}

{{/*
Peer that matches the pods of the release with one of the given components.
Params: root, components (list).
*/}}
{{- define "networkPolicy.componentsPeer" -}}
podSelector:
  matchLabels:
    {{- include "nebuly-platform.selectorLabels" .root | nindent 4 }}
  matchExpressions:
    - key: app.kubernetes.io/component
      operator: In
      values:
        {{- toYaml .components | nindent 8 }}
{{- end -}}

{{/*
Ingress rules of a component that serves HTTP: the pods of the release can always reach it and,
when a chart Ingress routes to it, so can the configured ingress controller.
Params: root, port, exposed (bool).
*/}}
{{- define "networkPolicy.httpRules" -}}
{{- $root := .root -}}
- from:
    - {{- include "networkPolicy.releasePeer" $root | nindent 6 }}
  ports:
    - protocol: TCP
      port: {{ .port }}
{{- $ic := $root.Values.networkPolicy.ingressController }}
{{- if and .exposed (or $ic.namespaceSelector $ic.podSelector) }}
- from:
    - {{- with $ic.namespaceSelector }}
      namespaceSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $ic.podSelector }}
      podSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
  ports:
    - protocol: TCP
      port: {{ .port }}
{{- end }}
{{- end -}}

{{/*
Ingress rule of the metrics scraper, on every port. Renders nothing when networkPolicy.monitoring
is off.
*/}}
{{- define "networkPolicy.monitoringRule" -}}
{{- $m := .Values.networkPolicy.monitoring -}}
{{- if $m.enabled }}
- from:
    - {{- if $m.namespaceSelector }}
      namespaceSelector:
        {{- toYaml $m.namespaceSelector | nindent 8 }}
      {{- end }}
      podSelector:
        {{- toYaml ($m.podSelector | default dict) | nindent 8 }}
{{- end }}
{{- end -}}

{{/*
A NetworkPolicy. The ingress rules are the given ones, then, when key is set, the monitoring rule
and networkPolicy.extraIngress.<key>. The default-deny policy has no key and no rules.
Params: root, name, key, podSelector (YAML), rules (YAML list, may be empty).
*/}}
{{- define "networkPolicy.render" -}}
{{- $root := .root -}}
{{- $rules := fromYamlArray (.rules | default "[]") -}}
{{- if .key }}
{{- $rules = concat $rules (fromYamlArray (include "networkPolicy.monitoringRule" $root | default "[]")) -}}
{{- $rules = concat $rules (get ($root.Values.networkPolicy.extraIngress | default dict) .key | default list) -}}
{{- end }}
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: {{ .name }}
  namespace: {{ include "nebuly-platform.namespace" $root }}
  labels:
    {{- include "nebuly-platform.labels" $root | nindent 4 }}
  annotations:
    {{- include "nebuly-platform.annotations" $root | nindent 4 }}
spec:
  podSelector:
    {{- .podSelector | nindent 4 }}
  policyTypes:
    - Ingress
  ingress:
    {{- if $rules }}
    {{- toYaml $rules | nindent 4 }}
    {{- else }} []
    {{- end }}
{{- end -}}

{{/*
Policy of a component of the release, selected by its selector labels.
Params: root, name, key, selectorLabels (YAML), rules (YAML list, optional).
*/}}
{{- define "networkPolicy.component" -}}
{{- $selector := printf "matchLabels:\n%s" (.selectorLabels | indent 2) -}}
{{- include "networkPolicy.render" (dict "root" .root "name" .name "key" .key "podSelector" $selector "rules" .rules) -}}
{{- end -}}

{{/*
Strimzi networkPolicyPeers of the Kafka listener: the platform pods that use Kafka, plus
networkPolicy.kafkaPeers.
*/}}
{{- define "networkPolicy.kafkaPeers" -}}
- {{- include "networkPolicy.componentsPeer" (dict "root" . "components" (fromYamlArray (include "networkPolicy.kafkaClients" .))) | nindent 2 }}
{{- with .Values.networkPolicy.kafkaPeers }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{/*
Peer of the Altinity operator pods installed by this release.
*/}}
{{- define "networkPolicy.clickhouseOperatorPeer" -}}
podSelector:
  matchLabels:
    app.kubernetes.io/name: altinity-clickhouse-operator
    app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{/*
Labels the Altinity operator puts on the ClickHouse and ClickHouse Keeper pods.
*/}}
{{- define "networkPolicy.clickhouseLabels" -}}
clickhouse.altinity.com/chi: {{ include "clickhouse.fullname" . }}
{{- end -}}

{{- define "networkPolicy.clickhouseKeeperLabels" -}}
clickhouse-keeper.altinity.com/chk: {{ include "clickhouse.fullname" . }}
{{- end -}}
