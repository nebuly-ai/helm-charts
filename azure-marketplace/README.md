# Azure package

Builds a copy of `nebuly-platform` for Azure Kubernetes applications: subcharts unpacked, and every image in `global.azure.images`. The shared chart stays the only source. Never edit `dist/`, which is generated and not committed.

```bash
./build.sh                                                  # write dist/
./build.sh --version 1.0.0 --registry registry.example.com  # the package to publish
./check.sh                                                  # check the package
./check.sh --skip-registry                                  # the same, without looking up the images
./check.sh --cpa                                            # also run Microsoft's `cpa verify`
```

Requirements: `helm`, `yq` v4, `git`, `patch`, `python3`, and `docker` to look up the images and to run `cpa`. Log in to `ghcr.io` first, and to Docker Hub if its rate limit is reached.

Do not run `helm dependency update` or `helm dependency build` on the package: they bring the archives back.

## Files

| File | Purpose |
|---|---|
| `offer/` | Manifest, installation form and ARM template. |
| `templates/` | Templates added to the chart. |
| `images.yaml` | Images of the package. Tags come from the values of `nebuly-platform`, unless set here. |
| `values.yaml` | Defaults of the package, with placeholders for the required values. |
| `patches/` | Changes to the chart and to the vendored subcharts. |
| `licenses/` | Licenses of the vendored subcharts, which their archives do not contain. |
| `all-on-values.yaml` | Turns on everything in the package, for `check.sh`. |
| `offer-test-parameters.json` | Test inputs of the form, for `check.sh`. |

## Differences from the shared chart

- Included subcharts: Strimzi and the ClickHouse operator. The others are removed.
- Not included: ClickHouse Keeper, MCP server, Slack bot, monitoring cronjob, Alloy, Loki and the OpenTelemetry collector. Enabling a component without an image in the package fails with an error.
- The key that signs the login tokens is created once, at installation, by a hook. The shared chart needs a secret made by hand.
- `extraObjects` is removed, because it can add any image.
- Strimzi runs one Kafka version. The operator does not start unless every version it supports has an image, so they all point to the same one. Do not set another version in a `Kafka` resource. The images for Kafka Bridge and for Kafka Connect builds are removed.
- The job that installs the ClickHouse CRDs runs `kubectl` directly, because the `kubectl` image has no shell.

## Before publishing

`offer/manifest.yaml` has placeholders: `applicationName`, `publisher`, `version` and `registryServer`. The build sets the last two with `--version` and `--registry`. Leave the `DONOTMODIFY` values as they are: the marketplace replaces them.

The images must already be in the registry, with the same names and tags.

## Installation form

The form installs the package on an existing cluster, in the `nebuly` namespace. It collects:

| Step | Inputs |
|---|---|
| Domain and login | Domain, ingress class, TLS secret, cert-manager issuer (optional), first administrator |
| PostgreSQL | Server, user, password, names of the two databases |
| Azure OpenAI | Endpoint, API key, three model deployments |
| AI models and GPU | Storage account and container, managed identity, model registry credentials, GPU node pool |
| Nebuly account | Tenant code, API key, remote support (off by default) |
| Internal databases | New ClickHouse and Redis passwords, ClickHouse backups (off by default) |

The services refuse some values at startup, and then the installation never completes. The form checks them first, so update it when a service changes its rules:

- The administrator password needs an uppercase letter, a lowercase letter and a number.
- The name of an Azure OpenAI deployment must be the name of its model, or end with it after a hyphen, such as `contoso-gpt-4.1`.

Rules for `mainTemplate.json`:

- Azure sends every setting as a string. Send a boolean only to turn something on: a template reads the string `false` as true.
- A list set by the form replaces the whole list of the chart, so send all its fields.
- Secrets are `securestring` parameters and go only in `configurationProtectedSettings`. An update must send all of them again.

To test on a real cluster, because only the extension shows them: `remoteAccess.enabled` and `clickhouse.backups.enabled` (booleans), the `ingress.hosts` and `ingress.tls` lists, and the keys with escaped dots (cert-manager annotation, GPU node selector).

## Updating

- **New image tag in `nebuly-platform`**: build again.
- **New input**: add it to the form and its outputs, to the parameters and settings of `mainTemplate.json`, and to `offer-test-parameters.json`.
- **New image**: add it to `images.yaml`, and turn on its component in `all-on-values.yaml`.
- **New subchart version**: update its version and checksum in `build.sh`, then its patch and license. The build stops when a patch does not match exactly.
