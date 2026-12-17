# GCP - Kubernetes bootstrap

![Version: 0.4.0](https://img.shields.io/badge/Version-0.4.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 0.3.2](https://img.shields.io/badge/AppVersion-0.3.2-informational?style=flat-square)

Helm chart for bootstrapping a Kubernetes cluster on GCP with all the dependencies required for installing [Nebuly Platform](https://nebuly.com).

**Homepage:** <https://nebuly.com>

## Requirements

| Repository | Name | Version |
|------------|------|---------|
| https://charts.jetstack.io | cert-manager(cert-manager) | ~v1.21 |
| https://charts.portefaix.xyz | secrets-store-csi-driver-provider-gcp | ~0.6.0 |
| https://helm.ngc.nvidia.com/nvidia | gpu-operator | ~26.7 |
| https://kubernetes-sigs.github.io/secrets-store-csi-driver/charts | secrets-store-csi-driver | ~1.6 |
| https://traefik.github.io/charts | traefik | ~41.3 |

## Installation

You can install this chart as a standalone, or you can install it as dependency
of `nebuly-platform` by setting the `bootstrap-gcp.enabled` value to `true`.

```yaml
bootstrap-gcp:
  enabled: true
```

You can refer to the Nebuly Platform
chart [installation instructions](../nebuly-platform/README.md#installation) for more
details.

## GKE Autopilot

GKE Autopilot rejects privileged DaemonSets and any change to `kube-system`, and installs the NVIDIA GPU
drivers itself. Install the chart as its own release with
[`values-gke-autopilot.yaml`](./values-gke-autopilot.yaml), which turns off the driver installer, the GPU
operator, and the Secrets Store CSI driver and its GCP provider, and keeps the cert-manager leader election
lease in the release namespace. Traefik and cert-manager are installed as usual.

```bash
helm pull oci://ghcr.io/nebuly-ai/helm-charts/bootstrap-gcp --untar
helm install nebuly-bootstrap ./bootstrap-gcp \
  --namespace nebuly-bootstrap \
  --create-namespace \
  -f bootstrap-gcp/values-gke-autopilot.yaml
```

If you use another namespace, set `cert-manager.global.leaderElection.namespace` to it. To mount secrets
from Secret Manager, enable the
[Secret Manager add-on](https://docs.cloud.google.com/secret-manager/docs/secret-manager-managed-csi-component)
of GKE instead of the Secrets Store CSI driver.

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| cert-manager | object | - | Settings of [cert-manager](https://cert-manager.io). |
| cert-manager.enabled | bool | `true` | If True, install cert-manager. |
| gpu-operator.cdi.default | bool | `true` |  |
| gpu-operator.cdi.enabled | bool | `true` |  |
| gpu-operator.driver.enabled | bool | `false` |  |
| gpu-operator.enabled | bool | `true` |  |
| gpu-operator.hostPaths.driverInstallDir | string | `"/home/kubernetes/bin/nvidia"` |  |
| gpu-operator.toolkit.installDir | string | `"/home/kubernetes/bin/nvidia"` |  |
| nvidia-device-plugin.enabled | bool | `true` |  |
| nvidiaDriverInstaller | object | - | Settings of the COS NVIDIA driver installer DaemonSet, installed in `kube-system`. Nodes where GKE already manages the GPU driver are skipped. |
| nvidiaDriverInstaller.enabled | bool | `true` | If True, install the driver installer. It is a privileged DaemonSet, which GKE Autopilot rejects: set to false there, Autopilot installs the GPU drivers itself. |
| secrets-store-csi-driver | object | - | Settings of the [Secrets Store CSI driver](https://secrets-store-csi-driver.sigs.k8s.io). |
| secrets-store-csi-driver-provider-gcp | object | - | Settings of the GCP provider of the Secrets Store CSI driver. |
| secrets-store-csi-driver-provider-gcp.enabled | bool | `true` | If True, install the provider. Disable it together with `secrets-store-csi-driver`. |
| secrets-store-csi-driver.enabled | bool | `true` | If True, install the driver. It runs a privileged DaemonSet, which GKE Autopilot rejects: use the GKE Secret Manager add-on there instead. |
| traefik.accessLog.enabled | bool | `true` |  |
| traefik.enabled | bool | `true` |  |
| traefik.ingressClass.enabled | bool | `true` |  |
| traefik.ingressClass.isDefaultClass | bool | `true` |  |
| traefik.ingressClass.name | string | `"traefik"` |  |
| traefik.providers.kubernetesIngress.enabled | bool | `true` |  |
| traefik.providers.kubernetesIngress.ingressClass | string | `"traefik"` |  |
| traefik.service.spec.type | string | `"LoadBalancer"` |  |

## Source Code

* <https://github.com/nebuly-ai/helm-charts>
