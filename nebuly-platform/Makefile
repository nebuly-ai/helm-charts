HELM_CHART_REGISTRY ?= oci://ghcr.io/nebuly-ai/helm-charts

##@ General

.PHONY: help
help: ## Display this help.
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage:\n  make \033[36m<target>\033[0m\n"} /^[a-zA-Z_0-9-]+:.*?##/ { printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2 } /^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) } ' $(MAKEFILE_LIST)


##@ Build dependencies

## Location to install dependencies to
LOCALBIN ?= $(shell pwd)/bin
$(LOCALBIN):
	mkdir -p $(LOCALBIN)

## Tools binaries
HELM_DOCS ?= $(LOCALBIN)/helm-docs

## Tools versions
HELM_DOCS_VERSION ?= v1.14.2

.PHONY: helm-docs-bin ## Download helm-docs if necessary
helm-docs-bin: $(HELM_DOCS)
$(HELM_DOCS): $(LOCALBIN)
	test -s $(LOCALBIN)/helm-docs || GOBIN=$(LOCALBIN) go install github.com/norwoodj/helm-docs/cmd/helm-docs@$(HELM_DOCS_VERSION)


##@ Helm charts
.PHONY: doc
doc: helm-docs-bin ## Generate Helm charts documentation
	$(HELM_DOCS) --chart-search-root . --document-dependency-values

##@ Tests

## Kubernetes version used to lint, render and validate the manifests. Every suite in tests/
## sets the same version in `capabilities`, since helm-unittest has no command-line flag for it.
KUBE_VERSION ?= 1.36.0
KUBE_MINOR := $(word 2,$(subst ., ,$(KUBE_VERSION)))
## Values files used for linting and schema validation. Falls back to the default values.
CI_VALUES ?= $(wildcard ci/*-values.yaml)
## CustomResourceDefinitions shipped by vendored subcharts are skipped: kubeconform has no schema for them.
KUBECONFORM_SCHEMAS ?= -skip CustomResourceDefinition -schema-location default \
	-schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

.PHONY: lint
lint: ## Lint the chart with each values file in ci/.
	@if [ -z "$(CI_VALUES)" ]; then helm lint --strict --kube-version $(KUBE_VERSION) . ; fi
	@for f in $(CI_VALUES); do echo "==> helm lint -f $$f"; helm lint --strict --kube-version $(KUBE_VERSION) . -f $$f || exit 1; done

.PHONY: unit-test
unit-test: ## Run the helm-unittest suites in tests/ (each one pinned to KUBE_VERSION).
	@missing=$$(grep -L '^  minorVersion: "$(KUBE_MINOR)"' tests/*_test.yaml); \
	if [ -n "$$missing" ]; then \
		echo "These suites do not set capabilities.minorVersion \"$(KUBE_MINOR)\" (Kubernetes $(KUBE_VERSION)):"; \
		echo "$$missing"; exit 1; \
	fi
	helm unittest --strict .

.PHONY: validate
validate: ## Render the chart with each values file in ci/ and validate the manifests with kubeconform.
	@if [ -z "$(CI_VALUES)" ]; then \
		helm template ci . --namespace ci --kube-version $(KUBE_VERSION) \
		| kubeconform -strict -summary -kubernetes-version $(KUBE_VERSION) $(KUBECONFORM_SCHEMAS) || exit 1; \
	fi
	@for f in $(CI_VALUES); do \
		echo "==> kubeconform -f $$f"; \
		helm template ci . --namespace ci --kube-version $(KUBE_VERSION) -f $$f \
		| kubeconform -strict -summary -kubernetes-version $(KUBE_VERSION) $(KUBECONFORM_SCHEMAS) || exit 1; \
	done

.PHONY: test
test: lint unit-test validate ## Run all chart checks.

.PHONY: helm-push
helm-push: ## Push the Helm chart to the Helm repository.
	helm package . --destination /tmp/nebuly
	helm push /tmp/nebuly/*.tgz $(HELM_CHART_REGISTRY)
	rm -rf /tmp/nebuly

