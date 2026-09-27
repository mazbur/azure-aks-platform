# azure-aks-platform

A learning project that builds an end-to-end GitOps platform on Azure: a reusable
Terraform module for AKS, a generic Helm chart that deploys the
[Online Boutique](https://github.com/GoogleCloudPlatform/microservices-demo)
microservices demo, and (in progress) an ArgoCD ApplicationSet that manages the
whole application set from Git.

> **Status: work in progress.** The Terraform module and the Helm chart are
> usable. The ArgoCD layer and the CI pipeline are not finished yet — see
> [Current status](#current-status).

---

## Architecture

```
                    ┌─────────────────────────────────────────┐
                    │  Git (this repo)                        │
                    │                                         │
                    │   microservices/        argocd/         │
                    │   ├─ Chart.yaml         └─ application  │
                    │   ├─ templates/            set.yaml     │
                    │   └─ values/                            │
                    │      ├─ frontend.yaml                   │
                    │      ├─ cartservice.yaml                │
                    │      └─ ... (12 total)                  │
                    └────────────────┬────────────────────────┘
                                     │  watches
                                     ▼
  ┌──────────────────────────────────────────────────────────────────┐
  │  AKS cluster  (provisioned by terraform-module/)                 │
  │                                                                  │
  │   ┌────────────┐      renders one Application per values file    │
  │   │  ArgoCD    │ ───────────────────────────────────────────┐    │
  │   └────────────┘                                            │    │
  │                                                             ▼    │
  │   ┌──────────────────────────────────────────────────────────┐   │
  │   │  Online Boutique                                         │   │
  │   │                                                          │   │
  │   │   frontend ──┬── productcatalogservice                   │   │
  │   │              ├── currencyservice                         │   │
  │   │              ├── cartservice ──── redis-cart             │   │
  │   │              ├── recommendationservice                   │   │
  │   │              ├── shippingservice                         │   │
  │   │              ├── adservice                               │   │
  │   │              └── checkoutservice ─┬── paymentservice     │   │
  │   │                                   └── emailservice       │   │
  │   │   loadgenerator ──> frontend                             │   │
  │   └──────────────────────────────────────────────────────────┘   │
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
├── microservices/             Generic Helm chart — one chart, many services
│   ├── Chart.yaml
│   ├── values.yaml            Defaults / fallback only
│   ├── templates/
│   │   ├── _helpers.tpl       Shared label + naming helpers
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   └── serviceAccount.yaml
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
├── argocd/
│   └── applicationset.yaml    ArgoCD ApplicationSet (stub — not finished)
│
└── .github/workflows/
    └── helm/helm-ci.yml       Helm CI pipeline (broken — see Known gaps)
```

---

## Current status

| Component | State | Notes |
|---|---|---|
| Terraform AKS module | ✅ Usable | Private cluster, workload identity, Azure CNI overlay |
| Helm chart templates | ✅ Renders clean | `helm lint` passes, all 12 values files render |
| Per-service values | ✅ All 12 present | Images pinned to Online Boutique `v0.10.1` |
| ArgoCD ApplicationSet | 🚧 Stub | 5-line placeholder, not yet written |
| Helm CI workflow | ❌ Broken | Wrong syntax, wrong location, invalid YAML |
| Terraform backend | ❌ Not configured | No remote state — local state only |
| Root module / examples | ❌ Missing | Module has no callable example |

---

## Prerequisites

| Tool | Version | Used for |
|---|---|---|
| Terraform | ≥ 1.9 | Provisioning the cluster |
| AzureRM provider | ≥ 5.0.0 | — |
| Helm | 3.x or 4.x | Rendering / installing the chart |
| kubectl | matching cluster | Cluster access |
| Azure CLI | recent | Auth + `az aks get-credentials` |
| pre-commit | optional | Terraform fmt/docs/tflint hooks |

---

## Part 1 — Provision the cluster

`terraform-module/` is a **module**, not a root configuration. Call it from your
own root module:

```hcl
module "aks_platform" {
  source = "github.com/mazbur/azure-aks-platform//terraform-module"

  # Required
  resource_group_name          = "rg-aks-learning"
  location                     = "westeurope"
  vnet_name                    = "vnet-aks"
  vnet_address_space           = ["10.0.0.0/16"]
  vnet_subnet_name             = "snet-aks-nodes"
  vnet_subnet_address_prefixes = ["10.0.0.0/22"]
  aks_cluster_name             = "aks-learning"

  # Common overrides
  aks_cluster_sku_tier                = "Free"
  aks_cluster_private_cluster_enabled = true
  aks_cluster_aad_rbac_group_ids      = ["<your-entra-group-object-id>"]

  tags = {
    Environment = "learning"
    Owner       = "tejas"
  }
}
```

```bash
terraform init
terraform plan
terraform apply
```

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
| `aks_cluster_private_cluster_enabled` | `true` | The API server is **not reachable from the internet**. You need a jumpbox, VPN, Bastion, or self-hosted runner inside the VNet to run `kubectl` — this directly affects how you bootstrap ArgoCD. |
| `aks_cluster_local_account_disabled` | `true` | The `aks_cluster_kube_config` output will be **empty**. Use `az aks get-credentials` with Entra ID auth instead. |
| `aks_cluster_azure_rbac_enabled` | `true` | Kubernetes RBAC is managed through Azure role assignments, not in-cluster `RoleBinding`s. |
| `aks_cluster_sku_tier` | `"Free"` | No uptime SLA. Fine for learning, not for production. |

### Key outputs

| Output | Use |
|---|---|
| `aks_cluster_name`, `resource_group_name` | `az aks get-credentials` |
| `aks_cluster_oidc_issuer_url` | Federating workload identities |
| `aks_cluster_kubelet_identity_object_id` | Granting `AcrPull` on an ACR |
| `aks_cluster_key_vault_secrets_provider_identity_client_id` | Key Vault access policies |
| `aks_cluster_private_fqdn` | Private API server endpoint |

Connect once applied:

```bash
az aks get-credentials \
  --resource-group "$(terraform output -raw resource_group_name)" \
  --name "$(terraform output -raw aks_cluster_name)"
```

---

## Part 2 — The Helm chart

`microservices/` is a **single generic chart reused for every service**. The
templates never change between services; only the values file does.

### How it is structured

- `values.yaml` — schema and defaults only. Contains no service-specific data.
- `values/<service>.yaml` — everything that differs per service: name, image,
  ports, probes, env vars, resources.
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
| `serviceAccount.create` | `true` | When `false`, no ServiceAccount is rendered — use when one already exists in the cluster (e.g. pre-bound to a workload identity) |
| `service.enabled` | `true` | When `false`, no Service is rendered. Used by `loadgenerator`, which is a pure client |
| `serviceAccount.annotations` | `{}` | Where `azure.workload.identity/client-id` goes when you wire up Workload Identity |

### Render and install

```bash
# Render a single service to stdout
helm template frontend microservices -f microservices/values/frontend.yaml

# Lint
helm lint microservices -f microservices/values/frontend.yaml

# Verify every service renders
for f in microservices/values/*.yaml; do
  svc=$(basename "$f" .yaml)
  helm template "$svc" microservices -f "$f" >/dev/null \
    && echo "✅ $svc" || echo "❌ $svc"
done

# Install one service manually
helm install frontend microservices \
  -f microservices/values/frontend.yaml \
  --namespace boutique --create-namespace
```

### Per-service notes

| Service | Port | Notable |
|---|---|---|
| `frontend` | 8080 → svc 80 | Only HTTP service; HTTP probes on `/_healthz` |
| `cartservice` | 7070 | Depends on `redis-cart` |
| `productcatalogservice` | 3550 | |
| `currencyservice` | 7000 | |
| `paymentservice` | 50051 | |
| `shippingservice` | 50051 | |
| `emailservice` | 8080 | |
| `checkoutservice` | 5050 | Fans out to 6 other services |
| `recommendationservice` | 8080 | Higher memory (220 Mi / 450 Mi) — Python |
| `adservice` | 9555 | Higher resources — JVM |
| `redis-cart` | 6379 | `readOnlyRootFilesystem: false` — Redis writes to disk |
| `loadgenerator` | — | `service.enabled: false`, no probes |

All gRPC services use `grpc_health_probe` exec probes; `frontend` uses HTTP and
`redis-cart` uses a TCP socket probe.

---

## Part 3 — ArgoCD (not finished)

The intended design is **one ApplicationSet with a Git files generator**: each
file in `microservices/values/` becomes one ArgoCD Application automatically.

```yaml
# argocd/applicationset.yaml — the shape it is heading toward
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: online-boutique
  namespace: argocd
spec:
  generators:
    - git:
        repoURL: https://github.com/mazbur/azure-aks-platform
        revision: main
        files:
          - path: microservices/values/*.yaml    # each file → one Application
  template:
    spec:
      source:
        path: microservices
        helm:
          valueFiles:
            - values/{{.path.filename}}          # relative to chart root
```

Because the values files live **inside** the chart directory, `valueFiles` paths
are relative to the chart and a single-source Application works — no multi-source
`$values` reference needed.

Still to do:
- [ ] Write the real ApplicationSet (`metadate` typo, empty `spec`)
- [ ] Decide the destination namespace and add `CreateNamespace=true`
- [ ] Add sync waves so `redis-cart` is healthy before `cartservice`
- [ ] Pin `targetRevision` to a tag or SHA rather than `main`
- [ ] Decide how ArgoCD itself gets installed (Terraform `helm_release` vs. manual)
- [ ] Solve API server reachability for the bootstrap — the cluster is private

---

## Known gaps

**CI workflow is non-functional.** `.github/workflows/helm/helm-ci.yml` has three
separate problems:
1. It sits in a **subdirectory** — GitHub Actions only discovers workflows
   directly in `.github/workflows/`.
2. It uses **Azure Pipelines syntax** (`trigger: include: branch:`) rather than
   GitHub Actions (`on: push: branches:`).
3. The path glob `- **/appHelmChart/templates/**` is **invalid YAML** — a scalar
   starting with `*` is parsed as an alias. It also still references the old
   `appHelmChart` directory name.

**Other gaps:**
- No Terraform remote backend — state is local only
- No root module or `examples/` directory to call the module
- `pre-commit` config only covers `terraform-module/`; nothing lints the chart
- No Ingress template — `frontend` is `ClusterIP`, so it is not reachable
  externally yet
- No HPA, PodDisruptionBudget, or NetworkPolicy templates
- No `values.schema.json` or chart tests
- Chart has no `initContainers` support, so `loadgenerator` cannot wait for
  `frontend` the way the upstream manifest does

---

## Roadmap

1. ~~Fix chart rendering~~ ✅
2. ~~Add `_helpers.tpl` and per-service values~~ ✅
3. Write the real ArgoCD ApplicationSet
4. Fix and flesh out the Helm CI workflow (`helm lint` + `kubeconform`)
5. Install ArgoCD and bootstrap the app set
6. Add an Ingress for `frontend`
7. Add a Terraform remote backend and a root module
8. Compare against the upstream `helm-chart/` in `microservices-demo`

---

## References

- [Online Boutique (microservices-demo)](https://github.com/GoogleCloudPlatform/microservices-demo)
- [ArgoCD ApplicationSet — Git generator](https://argo-cd.readthedocs.io/en/stable/operator-manual/applicationset/Generators-Git/)
- [AKS Workload Identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)
- [Azure CNI overlay networking](https://learn.microsoft.com/en-us/azure/aks/azure-cni-overlay)
- [Helm chart best practices](https://helm.sh/docs/chart_best_practices/)
