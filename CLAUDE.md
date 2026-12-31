# CLAUDE.md

Public repository of Helm charts used by customers to install Nebuly Platform. Anything committed here is public, and so is every published chart package.

## Layout

- `nebuly-platform/`: the main chart. Published to GHCR, Docker Hub and GAR.
- `bootstrap-aws/`, `bootstrap-azure/`, `bootstrap-gcp/`: cluster prerequisites (ingress, cert-manager, GPU plugins, CSI drivers). They are optional dependencies of `nebuly-platform`, pulled in via `file://../bootstrap-<cloud>`.
- `azure-marketplace/`: scripts that build the Azure package from `nebuly-platform`. See its `README.md`.
- Templates are named `<component>_<kind>.yaml` (for example `backend_deployment.yaml`). Shared logic lives in `_helpers.tpl` and `_<component>.tpl`.
- Use the existing helpers for names, labels and annotations (`<component>.fullname`, `<component>.labels`, `nebuly-platform.annotations`, `nebuly-platform.namespace`) instead of writing them by hand.
- Render every image of the `nebuly-platform` templates with the `nebuly-platform.image` helper, never from `image.repository` and `image.tag` directly. A new image needs its key in the `global.azure.images` comment in `values.yaml` and in `tests/images_test.yaml`.

## Checklist for every change

1. **Values**: every new value goes in `values.yaml` with a `# --` comment above it. helm-docs turns those comments into the README.
2. **Validation**: a required or constrained value gets a `chart.validateValues.<path>` template in `templates/_validation.tpl`, appended to `$messages` in `chart.validateValues`. Follow the existing message format (`values: <path>` then an indented explanation).
3. **Chart version**: bump `version` in the chart's `Chart.yaml` (see Versioning).
4. **Docs**: run `make doc` in the chart directory and commit the regenerated `README.md`. CI fails if it is out of date. Edit `README.md.gotmpl`, never `README.md` directly.
5. **Bootstrap charts**: if a bootstrap chart's version changes, update its range in `nebuly-platform/Chart.yaml` and run `helm dependency update nebuly-platform`.
6. **CHANGELOG**: only if the change is notable (see Changelog).
7. **Terraform modules**: if the change renames, removes or rejects a value, changes a default, or bumps a subchart, check the values templates of the Terraform modules (see Terraform modules) and tell the user which ones need to change.
8. **Azure package**: if the change touches images, subcharts or required values, run `azure-marketplace/build.sh` and `azure-marketplace/check.sh`.
9. **Cluster test**: test the change on a throwaway minikube cluster before opening the PR (see Cluster tests).

## Versioning

- Always bump at least the **patch** version of the chart.
- If any microservice image gets a **minor** (or major) bump, bump the chart's **minor** version and reset the patch to 0.
- `appVersion` is not used for releases. Leave it alone.

Microservice images live in `nebuly-platform/values.yaml` as `<component>.image.tag` (backend, frontend, event-ingestion, ingestion-worker, models-sync, inference, monitoring, tenant-registry, mcp-server, remote-access, slack-bot). An image update means: change the tag(s), bump `Chart.yaml`, then run `make doc`.

Image update rules:

- **Ingestion worker and inference always share the same tag.** `ingestionWorker.image.tag` and `primaryProcessing.image.tag` (the `nebuly-inference` image, also used by full-processing) must always be equal: when one changes, change the other to the same version, even if only one was requested.
- **Every new tag must exist on GHCR before committing.** Check each changed image, and stop and report any tag that is not found instead of committing it:

  ```bash
  docker manifest inspect ghcr.io/nebuly-ai/<image>:<tag> > /dev/null && echo found
  ```

  If the command fails because of authentication rather than a missing tag, ask the user to log in (`docker login ghcr.io`) instead of skipping the check.

## Terraform modules

Three public Terraform modules generate the `nebuly-platform` values file that customers install with. They pin no chart version, so each new chart release applies to the values they generate:

- [terraform-aws-nebuly-platform](https://github.com/nebuly-ai/terraform-aws-nebuly-platform)
- [terraform-azurerm-nebuly-platform](https://github.com/nebuly-ai/terraform-azurerm-nebuly-platform)
- [terraform-google-nebuly-platform](https://github.com/nebuly-ai/terraform-google-nebuly-platform)

The values come from `templates/helm-values.tpl.yaml` in each repository. To check them:

- Read the template on the latest `origin/main`, not a local checkout, which may be behind.
- Look for values the change renames or removes, and for subchart keys a new subchart schema rejects.
- Extract the affected block, replace the `${...}` placeholders with `example.com` style values, and render it on top of `ci/test-values.yaml` with `helm template`.
- List the modules that need changes, and the exact lines, in the chart PR and to the user.

## Changelog

`nebuly-platform/CHANGELOG.md` records only notable changes to the **Helm chart structure**: new or removed values, new components, changed defaults, migrations and breaking changes. Do not record microservice image bumps. Breaking changes go under a `### Breaking changes` heading with upgrade steps (see the v1.79.0 Kafka KRaft entry).

## Backward compatibility

Customers upgrade in place, so renaming or removing a value, or changing a default, can break their install. Prefer adding a new value and keeping a fallback to the old one in the template. If a break is unavoidable, document it in the CHANGELOG with upgrade steps.

## Verifying changes

Each chart has the same `make` targets, run from the chart directory. CI (`.github/workflows/ci.yaml`) runs them for every chart on PRs and on `main`:

```bash
make lint        # helm lint --strict --kube-version 1.36.0 with each ci/*-values.yaml
make unit-test   # helm-unittest suites in tests/ (needs the helm-unittest plugin)
make validate    # helm template with each ci/*-values.yaml, piped to kubeconform
make test        # all three
make doc && git diff --stat   # README must be committed
```

Install the tools with `helm plugin install https://github.com/helm-unittest/helm-unittest.git --verify=false` (drop `--verify=false` on Helm 3) and `brew install kubeconform`.

### Unit tests

- Tests live in `<chart>/tests/*_test.yaml` and use [helm-unittest](https://github.com/helm-unittest/helm-unittest). `tests/` and `ci/` are excluded from the package by `.helmignore`.
- `nebuly-platform` suites use `ci/minimal-values.yaml` as base values. Name a suite after the component it covers (`backend_deployment_test.yaml`).
- Everything runs against Kubernetes 1.36 (`KUBE_VERSION` in each chart's Makefile). helm-unittest has no flag for it, so every suite starts with `capabilities: {majorVersion: "1", minorVersion: "36"}`, and `make unit-test` fails on a suite without it. When moving to a new version, update `KUBE_VERSION` and every suite together.
- Every change to a template or to `_validation.tpl` comes with tests: one for each new branch (on and off), and a failing plus a passing case for each validation rule in `tests/validation_test.yaml`.
- Do not assert on microservice image tags or use snapshot tests: tags change with every image update.
- Add a values file to `ci/` when a feature needs a whole new configuration (for example external Kafka): lint and kubeconform run on every file there.

`helm template` on the default values fails validation on purpose. Render with the placeholder values in `nebuly-platform/ci/test-values.yaml` (excluded from the package by `.helmignore`):

```bash
helm template t nebuly-platform -f nebuly-platform/ci/test-values.yaml
```

If a new validation rule makes that file fail, add the new required value to it with an `example.com` style placeholder. Add `--set` flags to turn on the feature you changed (for example `kafka.external=true`, `clickhouse.enabled=true`, `loki.enabled=true`, `bootstrap-aws.enabled=true`) and check the resources it renders.

### Cluster tests

Lint, unit tests and kubeconform do not catch everything: an image that can no longer be pulled, an immutable field that blocks an upgrade, a rollout that hangs, or a change that breaks what the product reads (for example the labels the backend log export queries in Loki). So always test the change on a throwaway minikube cluster.

If `minikube` is not installed, do not skip the test: ask the user to install it (`brew install minikube`, Docker must be running) and wait.

- **Never touch the user's clusters.** The current kube context can be production. Give the test cluster its own kubeconfig file in the scratchpad, and set `KUBECONFIG` to it in every command: `KUBECONFIG=<scratchpad>/kubeconfig minikube start -p <name> --driver=docker`. Check afterwards that the default context has not changed.
- **Pull private images with `dockerconfig.json`.** Nebuly images on GHCR are private. Create a pull secret in the test namespace from the file and pass it to the chart:

  ```bash
  KUBECONFIG=<scratchpad>/kubeconfig kubectl -n <ns> create secret generic ghcr-pull \
    --type=kubernetes.io/dockerconfigjson \
    --from-file=.dockerconfigjson="$(git rev-parse --show-toplevel)/dockerconfig.json"
  ```

  Add `--set 'imagePullSecrets[0].name=ghcr-pull'` to `helm install`, `helm upgrade` and `helm template`.
  For test pods that the chart does not render, also attach the secret to the default service account: `kubectl -n <ns> patch serviceaccount default -p '{"imagePullSecrets":[{"name":"ghcr-pull"}]}'`.
  If the file is missing, ask the user for it instead of skipping the test. Never print, copy or log its contents.
- **Test the upgrade, not only a fresh install.** Install what `main` renders (from a `git worktree` of `origin/main`), write some data, apply the branch, and check that the workloads become ready and the data is still there. Then test a fresh install of the branch too.
- **Install only what the change touches.** The whole chart needs external services. Install the affected subchart with the chart's values (`yq '.loki' values.yaml`), or apply the affected templates with `helm template -s`, plus test pods that stand in for the platform.
- **Run the same queries the product runs.** Read the calling code in the other repositories (for example `nebuly-backend`) and repeat its requests, rather than only checking that pods are running.
- **Clean up.** Delete the profile with `minikube delete -p <name>` and remove the worktrees.

Report in the PR what was tested and what was not.

## Releases

Pushing a tag `<chart>-vX.Y.Z` (for example `nebuly-platform-vX.Y.Z`, matching the `Chart.yaml` version) triggers `.github/workflows/release.yaml`. It runs `make test` for that chart, then publishes to Docker Hub and GHCR, and to GAR for `nebuly-platform` and `bootstrap-gcp`. Never create or push tags, and never run `make helm-push`, unless explicitly asked.

## Do not commit

- `*.tmp.yaml` (local and staging values files), `dockerconfig.json`, `bin/`.
- Secrets, real hostnames, customer or tenant names, internal cluster details. Use `example.com` placeholders in docs and examples.

## Other

- Commits follow conventional commits, lowercase and imperative: `feat: ...`, `fix: ...`, `chore: update backend`.
- Adding a dependency with a copyleft license (LGPL, AGPL)? Add it to `NOTICE.md`.
- Super-linter runs on PRs (Markdown, natural language, bash/shfmt, gitleaks). Keep scripts in `nebuly-platform/files/` shfmt-clean.
