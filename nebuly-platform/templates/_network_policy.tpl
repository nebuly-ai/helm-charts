{{/*
NetworkPolicies of the platform (networkPolicy.enabled).

Each component has one policy with its callers and, with networkPolicy.egress.enabled, its
destinations. Both come from networkPolicy.callers, so the two sides always match. The
default-deny policy selects every pod with the chart's selector labels: not the OpenTelemetry
collector and Loki, which have their own `app.kubernetes.io/name`, nor ClickHouse and Kafka,
whose operators set the pod labels.
*/}}

{{/*
Who calls what: destination -> `app.kubernetes.io/component` of the callers.
*/}}
{{- define "networkPolicy.callers" -}}
backend:
  - nebuly-ingestion-worker
  - nebuly-processing-jobs
  - nebuly-full-processing
  - nebuly-mcp-server
  - nebuly-slack-bot
  - nebuly-monitoring
  - nebuly-remote-access
authService:
  - nebuly-backend
  - nebuly-backend-scheduler
  - nebuly-event-ingestion
  - nebuly-ingestion-worker
  - nebuly-processing-jobs
  - nebuly-full-processing
  - nebuly-mcp-server
  - nebuly-slack-bot
  - nebuly-remote-access
frontend:
  - nebuly-remote-access
remoteAccess:
  - nebuly-backend
redis:
  - nebuly-backend
  - nebuly-backend-scheduler
clickhouse:
  - nebuly-backend
  - nebuly-backend-scheduler
  - nebuly-clickhouse-cleanup
  - nebuly-pre-upgrade
  - nebuly-remote-access
clickhouseBackup:
  - clickhouse
kafka:
  - nebuly-event-ingestion
  - nebuly-ingestion-worker
  - nebuly-processing-jobs
  - nebuly-full-processing
  - nebuly-monitoring
collector:
  - nebuly-frontend
  - nebuly-frontend-v2
  - nebuly-backend
  - nebuly-backend-scheduler
  - nebuly-auth-service
  - nebuly-event-ingestion
  - nebuly-ingestion-worker
  - nebuly-processing-jobs
  - nebuly-full-processing
  - nebuly-mcp-server
  - nebuly-remote-access
  - nebuly-monitoring
  - nebuly-clickhouse-cleanup
  - nebuly-pre-upgrade
loki:
  - nebuly-backend
  - alloy
{{- /* The public URLs of the platform, when they resolve to the ingress controller pods. */}}
ingressController:
  - nebuly-backend
  - nebuly-backend-scheduler
  - nebuly-ingestion-worker
  - nebuly-processing-jobs
  - nebuly-full-processing
  - nebuly-slack-bot
{{- end -}}

{{/*
Keys of the policies, used by extraIngress and egress.externalByComponent. The value tells if the
component needs destinations outside the release (databases, model provider, storage, telemetry,
Kubernetes API).
*/}}
{{- define "networkPolicy.keys" -}}
frontend: true
frontendV2: true
backend: true
backendScheduler: true
authService: true
eventIngestion: true
ingestionWorker: true
fullProcessing: true
mcpServer: {{ .Values.mcpServer.sentry.enabled }}
slackBot: true
remoteAccess: true
alloy: true
redis: false
clickhouse: true
clickhouseKeeper: false
clickhouseBackups: false
clickhouseCleanup: true
processingJobs: true
monitoring: true
modelsSync: true
preUpgrade: true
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
Peer that matches the callers of a destination. Params: root, target.
*/}}
{{- define "networkPolicy.callersPeer" -}}
{{- $callers := get (include "networkPolicy.callers" .root | fromYaml) .target -}}
{{- include "networkPolicy.componentsPeer" (dict "root" .root "components" $callers) -}}
{{- end -}}

{{/*
Peer of the ingress controller pods. Renders nothing when no selector is set.
*/}}
{{- define "networkPolicy.ingressControllerPeer" -}}
{{- $peer := dict -}}
{{- range $selector := list "namespaceSelector" "podSelector" -}}
{{- with get $.Values.networkPolicy.ingressController $selector -}}
{{- $_ := set $peer $selector . -}}
{{- end -}}
{{- end -}}
{{- if $peer }}{{ toYaml $peer }}{{ end -}}
{{- end -}}

{{/*
Ingress rules of a component that serves HTTP: its callers and, when a chart Ingress routes to it,
the ingress controller. Params: root, target (key of networkPolicy.callers, optional), exposed (bool).
*/}}
{{- define "networkPolicy.httpRules" -}}
{{- $ports := list (dict "protocol" "TCP" "port" "http") -}}
{{- $rules := list -}}
{{- if .target -}}
{{- $peer := include "networkPolicy.callersPeer" . | fromYaml -}}
{{- $rules = append $rules (dict "from" (list $peer) "ports" $ports) -}}
{{- end -}}
{{- if .exposed -}}
{{- with include "networkPolicy.ingressControllerPeer" .root | fromYaml -}}
{{- $rules = append $rules (dict "from" (list .) "ports" $ports) -}}
{{- end -}}
{{- end -}}
{{- toYaml $rules -}}
{{- end -}}

{{/*
Ingress rules that every component gets: the metrics scraper and the trusted peers, on every port.
*/}}
{{- define "networkPolicy.commonIngressRules" -}}
{{- $rules := list -}}
{{- with .Values.networkPolicy.monitoring -}}
{{- if .enabled -}}
{{- $peer := dict "podSelector" (.podSelector | default dict) -}}
{{- if .namespaceSelector -}}
{{- $_ := set $peer "namespaceSelector" .namespaceSelector -}}
{{- end -}}
{{- $rules = append $rules (dict "from" (list $peer)) -}}
{{- end -}}
{{- end -}}
{{- with .Values.networkPolicy.trustedPeers -}}
{{- $rules = append $rules (dict "from" .) -}}
{{- end -}}
{{- toYaml $rules -}}
{{- end -}}

{{/*
In-cluster destinations of the release: key of networkPolicy.callers -> peer and ports. Only the
ones that are installed.
*/}}
{{- define "networkPolicy.destinations" -}}
{{- $http := list (dict "protocol" "TCP" "port" "http") -}}
{{- $destinations := dict -}}
{{- $components := dict "backend" "nebuly-backend" "authService" "nebuly-auth-service" "frontend" "nebuly-frontend" -}}
{{- if .Values.remoteAccess.enabled -}}
{{- $_ := set $components "remoteAccess" "nebuly-remote-access" -}}
{{- end -}}
{{- if .Values.redis.enabled -}}
{{- $_ := set $components "redis" "nebuly-redis" -}}
{{- end -}}
{{- range $key, $component := $components -}}
{{- $peer := include "networkPolicy.componentsPeer" (dict "root" $ "components" (list $component)) | fromYaml -}}
{{- $ports := ternary (list (dict "protocol" "TCP" "port" $.Values.redis.service.port)) $http (eq $key "redis") -}}
{{- $_ := set $destinations $key (dict "peer" $peer "ports" $ports) -}}
{{- end -}}
{{- if .Values.clickhouse.enabled -}}
{{- $peer := dict "podSelector" (dict "matchLabels" (include "networkPolicy.clickhouseLabels" . | fromYaml)) -}}
{{- $_ := set $destinations "clickhouse" (dict "peer" $peer "ports" (include "networkPolicy.clickhousePorts" . | fromYamlArray)) -}}
{{- $_ := set $destinations "clickhouseBackup" (dict "peer" $peer "ports" (include "networkPolicy.clickhouseBackupPorts" . | fromYamlArray)) -}}
{{- end -}}
{{- if not .Values.kafka.external -}}
{{- $peer := dict "podSelector" (dict "matchLabels" (dict "strimzi.io/cluster" (include "kafka.fullname" .))) -}}
{{- $_ := set $destinations "kafka" (dict "peer" $peer "ports" (list (dict "protocol" "TCP" "port" 9092))) -}}
{{- end -}}
{{- if .Values.collector.enabled -}}
{{- $peer := dict "podSelector" (dict "matchLabels" (dict "app.kubernetes.io/name" "collector" "app.kubernetes.io/instance" .Release.Name)) -}}
{{- $_ := set $destinations "collector" (dict "peer" $peer "ports" (list (dict "protocol" "TCP" "port" 4317) (dict "protocol" "TCP" "port" 4318))) -}}
{{- end -}}
{{- if .Values.loki.enabled -}}
{{- $peer := dict "podSelector" (dict "matchLabels" (dict "app.kubernetes.io/name" "loki" "app.kubernetes.io/instance" .Release.Name "app.kubernetes.io/component" "gateway")) -}}
{{- $_ := set $destinations "loki" (dict "peer" $peer "ports" (list (dict "protocol" "TCP" "port" (dig "gateway" "containerPort" 8080 .Values.loki)))) -}}
{{- end -}}
{{- with include "networkPolicy.ingressControllerPeer" . | fromYaml -}}
{{- $_ := set $destinations "ingressController" (dict "peer" .) -}}
{{- end -}}
{{- toYaml $destinations -}}
{{- end -}}

{{/*
Egress rules of a policy: DNS, the in-cluster destinations of its component, the given rules and
the external destinations. Params: root, key, component, egressRules (YAML list, optional).
*/}}
{{- define "networkPolicy.egressRules" -}}
{{- $egress := .root.Values.networkPolicy.egress -}}
{{- $rules := list (dict "ports" (list (dict "protocol" "UDP" "port" 53) (dict "protocol" "TCP" "port" 53))) -}}
{{- $component := .component -}}
{{- $callers := include "networkPolicy.callers" .root | fromYaml -}}
{{- range $target, $destination := include "networkPolicy.destinations" .root | fromYaml -}}
{{- if has $component (get $callers $target) -}}
{{- $rule := dict "to" (list $destination.peer) -}}
{{- with $destination.ports -}}
{{- $_ := set $rule "ports" . -}}
{{- end -}}
{{- $rules = append $rules $rule -}}
{{- end -}}
{{- end -}}
{{- $rules = concat $rules (fromYamlArray (.egressRules | default "[]")) -}}
{{- $byComponent := $egress.externalByComponent | default dict -}}
{{- if hasKey $byComponent .key -}}
{{- $rules = concat $rules (get $byComponent .key | default list) -}}
{{- else if get (include "networkPolicy.keys" .root | fromYaml) .key -}}
{{- $rules = concat $rules ($egress.external | default list) -}}
{{- end -}}
{{- toYaml $rules -}}
{{- end -}}

{{/*
A NetworkPolicy. The default-deny policy has no key and no rules.
Params: root, name, key, component, podSelector (YAML), rules and egressRules (YAML lists, optional).
*/}}
{{- define "networkPolicy.render" -}}
{{- $root := .root -}}
{{- $np := $root.Values.networkPolicy -}}
{{- $ingress := fromYamlArray (.rules | default "[]") -}}
{{- $egress := list -}}
{{- if .key -}}
{{- $ingress = concat $ingress (include "networkPolicy.commonIngressRules" $root | fromYamlArray) (get ($np.extraIngress | default dict) .key | default list) -}}
{{- $egress = include "networkPolicy.egressRules" . | fromYamlArray -}}
{{- end -}}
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
    {{- if $np.egress.enabled }}
    - Egress
    {{- end }}
  ingress:
    {{- toYaml ($ingress | default list) | nindent 4 }}
  {{- if $np.egress.enabled }}
  egress:
    {{- toYaml ($egress | default list) | nindent 4 }}
  {{- end }}
{{- end -}}

{{/*
Policy of a component of the release, selected by its selector labels.
Params: root, name, key, selectorLabels (YAML), rules (YAML list, optional).
*/}}
{{- define "networkPolicy.component" -}}
{{- $labels := fromYaml .selectorLabels -}}
{{- $selector := toYaml (dict "matchLabels" $labels) -}}
{{- include "networkPolicy.render" (dict "root" .root "name" .name "key" .key "component" (get $labels "app.kubernetes.io/component") "podSelector" $selector "rules" .rules) -}}
{{- end -}}

{{/*
Strimzi networkPolicyPeers of the Kafka listener: the platform pods that use Kafka, plus
networkPolicy.trustedPeers and networkPolicy.kafkaPeers.
*/}}
{{- define "networkPolicy.kafkaPeers" -}}
{{- $clients := include "networkPolicy.callersPeer" (dict "root" . "target" "kafka") | fromYaml -}}
{{- toYaml (concat (list $clients) (.Values.networkPolicy.trustedPeers | default list) (.Values.networkPolicy.kafkaPeers | default list)) -}}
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

{{/*
SQL over HTTP and native protocol. The backup jobs also use the clickhouse-backup REST API.
*/}}
{{- define "networkPolicy.clickhousePorts" -}}
- protocol: TCP
  port: 8123
- protocol: TCP
  port: 9000
{{- end -}}

{{- define "networkPolicy.clickhouseBackupPorts" -}}
{{ include "networkPolicy.clickhousePorts" . }}
- protocol: TCP
  port: 7171
{{- end -}}
