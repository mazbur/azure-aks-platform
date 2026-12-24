# azure-aks-platform

A portfolio/learning project that builds an end-to-end GitOps platform on Azure:
a reusable Terraform module for AKS (plus a runnable example with remote state
backend config), a generic Helm chart deploying the
[Online Boutique](https://github.com/GoogleCloudPlatform/microservices-demo)
microservices demo, ArgoCD manifests managing both workloads and observability
from Git, Prometheus + Alertmanager + Grafana (`kube-prometheus-stack`) with
AKS-aware defaults, and GitHub Actions CI workflows validating Helm, ArgoCD,
monitoring manifests, and Terraform.

> **Status: complete (ArgoCD manifests only — ArgoCD installation/bootstrap is
> intentionally out of scope).** See [Current status](#current-status).

---

## Architecture

```
                    ┌──────────────────────────────────────────┐
                    │  Git (this repo)                         │
                    │                                          │
                    │   microservices/   monitoring/   argocd/ │
                    │   ├─ Chart.yaml    ├─ values.yaml ├─ app │
                    │   ├─ schema.json   ├─ manifests/  │  set │
                    │   ├─ templates/    └─ kv-spc.ex   └─ mon │
                    │   └─ values/ (12)                        │
                    └────────────────┬─────────────────────────┘
                                     │  watches
                                     ▼
  ┌──────────────────────────────────────────────────────────────────┐
  │  AKS cluster  (provisioned by terraform-module/)                 │
  │                                                                  │
  │   ┌────────────┐  RollingSync (0→1→2→3)   ┌───────────────────┐  │
  │   │  ArgoCD    │ ───────────────────────> │ Online Boutique   │  │
  │   │            │                          │ (ns: boutique)    │  │
  │   │            │  multi-source + SSA      │ Ingress → frontend│  │
  │   │            │ ─────────┐               │ + 10 services     │  │
  │   └────────────┘          │               │ + loadgenerator   │  │
  │                           ▼               └─────────▲─────────┘  │
  │   ┌─────────────────────────────────────────────────┴─────────┐  │
  │   │  Observability (ns: monitoring)                           │  │
  │   │                                                           │  │
  │   │   Prometheus (7d / 10Gi) ── scrapes kube-state-metrics    │  │
  │   │     ├─ Alertmanager (2Gi)           & cAdvisor            │  │
  │   │     └─ PrometheusRule (Online Boutique workload alerts)   │  │
  │   │   Grafana (5Gi, AKS App Routing Ingress)                  │  │
  │   │     ├─ Sidecar dashboard (Online Boutique — Overview)     │  │
  │   │     └─ Admin creds via existingSecret (Key Vault CSI)     │  │
  │   └───────────────────────────────────────────────────────────┘  │
  └──────────────────────────────────────────────────────────────────┘
```

---

## Repository layout

```
.
├── terraform-module/          Reusable Terraform module: RG, VNet, subnet, AKS
│   ├── main.tf                AKS cluster resource
│   ├── network.tf             VNet + node subnet
│   ├── rg.tf                  Resource group (optional, see create_resource_group)
│   ├── locals.tf              Derived values (DNS prefix, kube-dns IP, tags)
│   ├── variables.tf           Module inputs
│   ├── outputs.tf             Module outputs
│   └── versions.tf            Terraform + provider constraints
│
├── examples/
│   └── basic/                 Runnable root module calling ../../terraform-module
│       ├── main.tf            Module invocation
│       ├── providers.tf       AzureRM 5.x provider block
│       ├── versions.tf        Terraform + provider constraints
│       ├── backend.tf         Partial AzureRM remote state backend config
│       ├── backend.hcl.example
│       ├── variables.tf
│       ├── outputs.tf
│       └── terraform.tfvars.example
│
├── microservices/             Generic Helm chart (v0.2.0) — one chart, many services
│   ├── Chart.yaml
│   ├── values.yaml            Defaults / fallback only
│   ├── values.schema.json     JSON Schema validation for values files
│   ├── templates/
│   │   ├── _helpers.tpl       Shared label + naming helpers
│   │   ├── deployment.yaml    Supports replicaCount + initContainers
│   │   ├── service.yaml
│   │   ├── serviceAccount.yaml
│   │   ├── ingress.yaml       Optional Ingress (AKS App Routing default)
│   │   ├── hpa.yaml           Optional HorizontalPodAutoscaler (autoscaling/v2)
│   │   ├── pdb.yaml           Optional PodDisruptionBudget (policy/v1)
│   │   └── networkpolicy.yaml Optional NetworkPolicy (networking.k8s.io/v1)
│   └── values/                One file per service — the per-service overrides
│       ├── adservice.yaml
│       ├── cartservice.yaml
│       ├── checkoutservice.yaml
│       ├── currencyservice.yaml
│       ├── emailservice.yaml
│       ├── frontend.yaml
│       ├── loadgenerator.yaml
│       ├── paymentservice.yaml
│       ├── productcatalogservice.yaml
│       ├── recommendationservice.yaml
│       ├── redis-cart.yaml
│       └── shippingservice.yaml
│
├── monitoring/                Observability stack (kube-prometheus-stack)
│   ├── values.yaml            AKS-tuned values (Prometheus, Alertmanager, Grafana)
│   ├── keyvault-secretproviderclass.yaml.example  Key Vault CSI → Grafana secret
│   └── manifests/
│       ├── prometheus-rules.yaml                  Online Boutique alert rules
│       └── grafana-dashboard-boutique.yaml        Provisioned Grafana dashboard
│
├── argocd/
│   ├── applicationset.yaml    ArgoCD ApplicationSet (Git files generator + RollingSync)
│   └── monitoring.yaml        Multi-source Application for kube-prometheus-stack
│
├── .pre-commit-config.yaml    YAML/JSON, Terraform, and Helm lint hooks
└── .github/workflows/
    ├── helm-ci.yml            Helm, ArgoCD, kubeconform, dashboard JSON & monitoring CI
    └── terraform-ci.yml       terraform fmt + validate + tflint
```

---

## Current status

| Component | State | Notes |
|---|---|---|
| Terraform AKS module | ✅ Complete | Private cluster, workload identity, Azure CNI overlay, Key Vault CSI |
| Terraform example + backend | ✅ Complete | `examples/basic/` with partial `azurerm` remote backend |
| Helm chart templates | ✅ Complete | Deployment (`initContainers`, `replicaCount`), Service, SA, Ingress, HPA, PDB, NetworkPolicy |
| Helm values schema | ✅ Complete | `values.schema.json` (draft-07) |
| Per-service values | ✅ Complete | All 12 services pinned to Online Boutique `v0.10.1`; Ingress on `frontend`, wait `initContainer` on `loadgenerator` |
| ArgoCD ApplicationSet | ✅ Complete | Git files generator targeting `boutique`, `CreateNamespace=true`, `RollingSync` waves |
| Observability (Prometheus & Grafana) | ✅ Complete | Multi-source ArgoCD `Application`, AKS-tuned `kube-prometheus-stack`, `PrometheusRule` alerts, Grafana dashboard, Key Vault CSI secret example |
| CI workflows | ✅ Complete | `.github/workflows/helm-ci.yml` and `.github/workflows/terraform-ci.yml` |
| Pre-commit hooks | ✅ Complete | Root `.pre-commit-config.yaml` covering YAML/JSON, Terraform, and Helm |
| ArgoCD installation | ⏭ Out of scope | Only the Application / ApplicationSet manifests are managed in this repo |

---

## Prerequisites

| Tool | Version | Used for |
|---|---|---|
| Terraform | ≥ 1.9 | Provisioning the cluster |
| AzureRM provider | ≥ 5.0.0 | — (note: 5.x does not auto-register legacy Azure Resource Providers) |
| Helm | 3.x or 4.x | Rendering / linting / installing charts |
| kubeconform | ≥ 0.6 | Manifest & CRD schema validation (used in CI) |
| kubectl | matching cluster | Cluster access |
| Azure CLI | recent | Auth + `az aks get-credentials` |
| pre-commit | optional | Local YAML/JSON/Terraform/Helm checks |

---

## Part 1 — Provision the cluster

`terraform-module/` is a reusable **module**. Use `examples/basic/` as a starting
point with remote state:

```bash
cd examples/basic

cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
# Edit both files with your storage account, Entra group ID, and names

terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

For syntax validation without Azure credentials:

```bash
terraform -chdir=examples/basic init -backend=false
terraform -chdir=examples/basic validate
```

> **Note for AzureRM 5.x:** Ensure `Microsoft.ContainerService`,
> `Microsoft.Network`, and `Microsoft.KeyVault` are registered in your Azure
> subscription before running `terraform apply`.

### What the module creates

- **Resource group** — optional, set `create_resource_group = false` to reuse one
- **Virtual network** + **node subnet** (with `Microsoft.KeyVault` service endpoint)
- **AKS cluster** with:
  - Azure CNI in **overlay** mode (pods `192.168.0.0/16`, services `172.16.0.0/16`)
  - **Private API server** by default
  - **Entra ID (AAD) RBAC** + **Azure RBAC** for Kubernetes authorization
  - **Workload Identity** + OIDC issuer enabled
  - **Key Vault secrets CSI driver** with 2 m rotation
  - Autoscaling system node pool, `Standard_D4ds_v5`, AzureLinux, zones 1–3, 3→6 nodes
  - Host encryption on, node public IPs off

### Notable defaults to be aware of

| Variable | Default | Why it matters |
|---|---|---|
| `aks_cluster_private_cluster_enabled` | `true` | The API server is **not reachable from the internet**. You need a jumpbox, VPN, Bastion, or self-hosted runner inside the VNet to run `kubectl`. |
| `aks_cluster_local_account_disabled` | `true` | The `aks_cluster_kube_config` output will be **empty**. Use `az aks get-credentials` with Entra ID auth instead. |
| `aks_cluster_azure_rbac_enabled` | `true` | Kubernetes RBAC is managed through Azure role assignments, not in-cluster `RoleBinding`s. |
| `aks_cluster_sku_tier` | `"Free"` | No uptime SLA. Fine for learning, not for production. |

### Key outputs

| Output | Use |
|---|---|
| `aks_cluster_name`, `resource_group_name` | `az aks get-credentials` |
| `aks_cluster_oidc_issuer_url` | Federating workload identities |
| `aks_cluster_kubelet_identity_object_id` | Granting `AcrPull` on an ACR |
| `aks_cluster_key_vault_secrets_provider_identity_client_id` | Key Vault access policies (e.g., Grafana secret sync) |
| `aks_cluster_private_fqdn` | Private API server endpoint |

Connect once applied:

```bash
az aks get-credentials \
  --resource-group "$(terraform -chdir=examples/basic output -raw resource_group_name)" \
  --name "$(terraform -chdir=examples/basic output -raw aks_cluster_name)"
```

---

## Part 2 — The Helm chart

`microservices/` is a **single generic chart reused for every service**. The
templates never change between services; only the values file does.

### How it is structured

- `values.yaml` — schema and defaults only. Contains no service-specific data.
- `values.schema.json` — draft-07 JSON Schema checked automatically by `helm lint` and `helm template`.
- `values/<service>.yaml` — everything that differs per service: name, image,
  ports, probes, env vars, resources, and optional Ingress/initContainers/sync wave.
- `templates/_helpers.tpl` — generates labels and names so no values file has to
  repeat them.

### Helpers

| Helper | Produces |
|---|---|
| `microservices.selectorLabels` | `app.kubernetes.io/name` + `app.kubernetes.io/instance` — the small, **immutable** set used in `matchLabels` and the Service selector |
| `microservices.labels` | Selector labels + `helm.sh/chart` + `app.kubernetes.io/managed-by` — used in resource metadata |
| `microservices.serviceAccountName` | `serviceAccount.name`, falling back to `deployment.name` |
| `microservices.containerName` | `deployment.containerName`, falling back to `deployment.name` |

### Toggles worth knowing

| Value | Default | Effect |
|---|---|---|
| `argocd.syncWave` | `"1"` | Label value used by ArgoCD `RollingSync` (alphanumeric for K8s label validity) |
| `serviceAccount.create` | `true` | When `false`, no ServiceAccount is rendered |
| `serviceAccount.annotations` | `{}` | Where `azure.workload.identity/client-id` goes when wiring up Workload Identity |
| `deployment.replicaCount` | `1` | Omitted automatically when `autoscaling.enabled` is `true` |
| `deployment.initContainers` | `[]` | Init containers added to the pod spec (used by `loadgenerator`) |
| `service.enabled` | `true` | When `false`, no Service is rendered (used by `loadgenerator`) |
| `ingress.enabled` | `false` | Renders an `Ingress` (`className` defaults to `webapprouting.kubernetes.azure.com`) |
| `autoscaling.enabled` | `false` | Renders a `HorizontalPodAutoscaler` (`autoscaling/v2`) |
| `podDisruptionBudget.enabled` | `false` | Renders a `PodDisruptionBudget` (`policy/v1`) — set `minAvailable` or `maxUnavailable` |
| `networkPolicy.enabled` | `false` | Renders a `NetworkPolicy` (`networking.k8s.io/v1`) |

### Render and install

```bash
# Lint default values and every service strictly (including values.schema.json)
helm lint microservices --strict
for f in microservices/values/*.yaml; do
  svc=$(basename "$f" .yaml)
  helm lint microservices --strict -f "$f" \
    && helm template "$svc" microservices -f "$f" --namespace boutique >/dev/null \
    && echo "✅ $svc" || echo "❌ $svc"
done

# Install one service manually
helm install frontend microservices \
  -f microservices/values/frontend.yaml \
  --namespace boutique --create-namespace
```

### Per-service notes

| Service | Sync Wave | Port | Notable |
|---|---|---|---|
| `redis-cart` | `0` | 6379 | `readOnlyRootFilesystem: false` — Redis writes to disk |
| `cartservice` | `1` | 7070 | Depends on `redis-cart` |
| `productcatalogservice` | `1` | 3550 | |
| `currencyservice` | `1` | 7000 | |
| `paymentservice` | `1` | 50051 | |
| `shippingservice` | `1` | 50051 | |
| `emailservice` | `1` | 8080 | |
| `checkoutservice` | `1` | 5050 | Fans out to 6 other services |
| `recommendationservice` | `1` | 8080 | Higher memory (220 Mi / 450 Mi) — Python |
| `adservice` | `1` | 9555 | Higher resources — JVM |
| `frontend` | `2` | 8080 → svc 80 | Only HTTP service; HTTP probes on `/_healthz`; `Ingress` enabled (`webapprouting.kubernetes.azure.com`) |
| `loadgenerator` | `3` | — | `service.enabled: false`, `frontend-check` initContainer |

All gRPC services use `grpc_health_probe` exec probes; `frontend` uses HTTP and
`redis-cart` uses a TCP socket probe.

---

## Part 3 — ArgoCD ApplicationSet

`argocd/applicationset.yaml` uses a **Git files generator** with `goTemplate: true`
so each file under `microservices/values/` automatically becomes an ArgoCD
`Application` in the `boutique` namespace (`CreateNamespace=true`).

- **Wave ordering (`RollingSync`)**:
  - Wave `0`: `redis-cart`
  - Wave `1`: core backend microservices (default when `argocd.syncWave` is omitted)
  - Wave `2`: `frontend`
  - Wave `3`: `loadgenerator`
- **Progressive Syncs requirement**: `RollingSync` requires
  `applicationsetcontroller.enable.progressive.syncs: "true"` in
  `argocd-cmd-params-cm`.
- **Auto-sync interaction**: When `RollingSync` is active, ArgoCD disables
  per-Application `syncPolicy.automated` and drives syncs step by step. If you
  run ArgoCD without Progressive Syncs enabled, remove the `strategy:` block in
  `argocd/applicationset.yaml` and uncomment the `automated:` block
  (`prune: true`, `selfHeal: true`).

Apply once ArgoCD is installed in your cluster:

```bash
kubectl apply -f argocd/applicationset.yaml
```

> ArgoCD installation itself and private-cluster bootstrap access are
> intentionally left out of scope of this repository.

---

## Part 4 — Observability (Prometheus & Grafana)

`argocd/monitoring.yaml` is a **multi-source ArgoCD `Application`** that deploys
the upstream `prometheus-community/kube-prometheus-stack` Helm chart (`96.9.1`)
configured with [monitoring/values.yaml](monitoring/values.yaml), plus custom
manifests in `monitoring/manifests/`, into the `monitoring` namespace.

### AKS-specific & production-minded design choices

- **`ServerSideApply=true`** — Prometheus Operator CRDs exceed the 262 KB
  client-side `last-applied-configuration` annotation limit; Server-Side Apply
  avoids sync failures.
- **Managed control-plane scrape exclusions** — `kubeControllerManager`,
  `kubeEtcd`, `kubeScheduler`, and `kubeProxy` scraping are disabled because AKS
  does not expose control-plane metrics endpoints to user pods, preventing
  permanent false-positive `TargetDown` alerts.
- **Lightweight, persistent sizing** — Prometheus `7d` retention / `8GB` size cap
  on a `10Gi` `managed-csi` PVC, Alertmanager on `2Gi`, Grafana on `5Gi`, with
  bounded resource requests/limits suitable for a 3-node AKS learning cluster.
- **No hardcoded credentials** — Grafana reads admin credentials from the
  `grafana-admin-credentials` Secret (`existingSecret`). See
  [monitoring/keyvault-secretproviderclass.yaml.example](monitoring/keyvault-secretproviderclass.yaml.example)
  to sync it from Azure Key Vault using the CSI driver enabled by
  `terraform-module/`.
- **Ingress ready for AKS App Routing** — Grafana Ingress defaults to
  `ingressClassName: webapprouting.kubernetes.azure.com` with `grafana.example.com`
  and a commented TLS block for cert-manager / Key Vault TLS.
- **Real metrics without app instrumentation** — Online Boutique `v0.10.1` does
  not expose custom Prometheus `/metrics` endpoints, so both the alert rules and
  Grafana dashboard rely on `kube-state-metrics` and `cAdvisor` metrics that work
  out of the box:
  - **Alerts** ([monitoring/manifests/prometheus-rules.yaml](monitoring/manifests/prometheus-rules.yaml)):
    `BoutiqueDeploymentUnavailable`, `BoutiquePodCrashLooping`,
    `BoutiquePodNotReady`, `BoutiqueHighMemoryUsage`, `BoutiqueHighCPUThrottling`
  - **Dashboard** ([monitoring/manifests/grafana-dashboard-boutique.yaml](monitoring/manifests/grafana-dashboard-boutique.yaml)):
    auto-loaded by the Grafana sidecar (`grafana_dashboard: "1"` label) — covers
    available deployments, restarts, CPU/memory usage, CPU throttling, and
    available vs. desired replicas.

Deploy the Secret first, then apply the ArgoCD Application:

```bash
# Quick learning setup (or use monitoring/keyvault-secretproviderclass.yaml.example)
kubectl create namespace monitoring
kubectl -n monitoring create secret generic grafana-admin-credentials \
  --from-literal=admin-user=admin \
  --from-literal=admin-password='<strong-password>'

kubectl apply -f argocd/monitoring.yaml
```

---

## Part 5 — CI & pre-commit

- **[.github/workflows/helm-ci.yml](.github/workflows/helm-ci.yml)**: runs on
  changes to `microservices/**`, `monitoring/**`, or `argocd/**`. Executes
  `helm lint --strict` (default values + all 12 service files), renders each
  service with `helm template` and validates via `kubeconform`, validates
  `argocd/applicationset.yaml`, `argocd/monitoring.yaml`, and
  `monitoring/manifests/*.yaml` against the CRD catalog, verifies embedded
  Grafana dashboard JSON, and renders `monitoring/values.yaml` against the
  upstream `kube-prometheus-stack` chart.
- **[.github/workflows/terraform-ci.yml](.github/workflows/terraform-ci.yml)**:
  runs on changes to `terraform-module/**` or `examples/**`. Runs
  `terraform fmt -check -recursive`, `terraform init -backend=false && terraform validate`
  for both `terraform-module` and `examples/basic`, and `tflint --recursive`.
- **[.pre-commit-config.yaml](.pre-commit-config.yaml)**: local hooks for
  YAML/JSON syntax, trailing whitespace, EOF fixers, `terraform_fmt`,
  `terraform_docs`, `terraform_tflint`, and `helm lint --strict`.

---

## Roadmap

1. ~~Fix chart rendering~~ ✅
2. ~~Add `_helpers.tpl` and per-service values~~ ✅
3. ~~Write the real ArgoCD ApplicationSet with sync waves~~ ✅
4. ~~Fix and expand CI workflows (`helm lint`, `kubeconform`, Terraform CI)~~ ✅
5. ~~Add Ingress, `initContainers`, `values.schema.json`, HPA, PDB, and NetworkPolicy support~~ ✅
6. ~~Add `examples/basic/` root module and remote backend config~~ ✅
7. ~~Move and expand `.pre-commit-config.yaml`~~ ✅
8. ~~Add Prometheus, Alertmanager, and Grafana via `kube-prometheus-stack` (ArgoCD multi-source)~~ ✅
9. Optional future enhancement: OpenTelemetry Collector / Tempo tracing and Loki log aggregation

---

## References

- [Online Boutique (microservices-demo)](https://github.com/GoogleCloudPlatform/microservices-demo)
- [ArgoCD ApplicationSet — Git generator](https://argo-cd.readthedocs.io/en/stable/operator-manual/applicationset/Generators-Git/)
- [ArgoCD ApplicationSet — Progressive Syncs (RollingSync)](https://argo-cd.readthedocs.io/en/stable/operator-manual/applicationset/Progressive-Syncs/)
- [ArgoCD Multiple Sources for an Application](https://argo-cd.readthedocs.io/en/stable/user-guide/multiple_sources/)
- [kube-prometheus-stack Helm chart](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack)
- [AKS Key Vault Secrets Store CSI driver](https://learn.microsoft.com/en-us/azure/aks/csi-secrets-store-driver)
- [AKS Application Routing add-on](https://learn.microsoft.com/en-us/azure/aks/app-routing)
- [AKS Workload Identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)
- [Azure CNI overlay networking](https://learn.microsoft.com/en-us/azure/aks/azure-cni-overlay)
- [Helm chart best practices](https://helm.sh/docs/chart_best_practices/)
