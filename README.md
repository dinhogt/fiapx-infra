# fiapx-infra

Terraform da homolog FIAP X (ADR-013): roots `bootstrap/`, `data/` e `platform/`.

## Modo padrão: preparado, sem custo AWS

O código fica pronto no GitHub. **Nada** de `data/`/`platform/` fica no ar fora da janela de demo (D22, budget 50 USD).

1. Secrets e variables só no **GitHub** — ver [`docs/github-config.md`](docs/github-config.md).
2. `ENABLE_OIDC_CD=false` em todos os repos → CD não assume role nem aplica.
3. Rodar (local, uma vez): `./scripts/prepare-github-config.sh`

Não versionar: `backend.hcl`, `*.tfvars` (exceto `*.example`), `.env`, chaves.

## F7.1 — State + OIDC (código pronto; apply sob demanda)

### Pré-requisitos no GitHub (sem AWS)

```bash
./scripts/prepare-github-config.sh
# confere: gh variable list -R dinhogt/fiapx-infra  → ENABLE_OIDC_CD=false
```

### Quando for abrir a janela de homolog (🛑 custo)

```bash
# 1) State remoto
./scripts/bootstrap-state.sh us-east-1

# 2) Roles OIDC
cd bootstrap
cp backend.hcl.example backend.hcl   # bucket = fiapx-tfstate-<accountId>
# opcional: cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend.hcl
terraform plan
terraform apply                      # 🛑

# 3) Secrets no GitHub (nunca no repo)
# terraform output -json gha_role_arns
# printf '%s' '<arn>' | gh secret set AWS_ROLE_ARN -R dinhogt/<repo>
```

Roles: `gha-fiapx-infra`, `gha-fiapx-auth-service`, `gha-fiapx-video-service`, `gha-fiapx-video-worker`, `gha-fiapx-notification-service`.

### Verificação offline (sem backend / sem AWS)

```bash
cd bootstrap && terraform init -backend=false && terraform validate
```

Com state já criado: `terraform init -backend-config=backend.hcl`.

## F7.2 — Root `data/` (código pronto; apply sob demanda)

VPC (2 AZ, 1 NAT), RDS PG16 (`rds.force_ssl`, master no Secrets Manager), Valkey Multi-AZ (TLS+AUTH), S3 vídeos (lifecycle + SecureTransport), Budget 50 USD, secrets `fiapx/homolog/*`.

```bash
cd data
cp backend.hcl.example backend.hcl   # após bootstrap-state
terraform init -backend=false && terraform validate
# Com AWS autenticado (sem apply):
# terraform init -backend-config=backend.hcl && terraform plan
checkov -d . --framework terraform --config-file .checkov.yaml
```

## Roots

| Root | State key | Fase | Custo |
|---|---|---|---|
| `bootstrap/` | `bootstrap/terraform.tfstate` | F7.1 | mínimo (OIDC/IAM + state) |
| `data/` | `data/homolog/terraform.tfstate` | F7.2 | alto — só na janela |
| `platform/` | `platform/homolog/terraform.tfstate` | F7.3 | alto — só na janela |

## F7.3 — Root `platform/` (código pronto; apply sob demanda)

EKS (KMS S-03, pools `apps` + `worker` spot D34), NodePort SG (S-05), SQS/SNS (B8), NLB instance + API GW + `x-client-ip` (S-01), IRSA (B14), ECR, Helm (CA, KEDA, kube-prometheus-stack, Loki, Tempo, Alloy).

```bash
cd platform
terraform init -backend=false && terraform validate
# Após data/ apply + AWS login:
# terraform init -backend-config=backend.hcl && terraform plan
```

## Workflows (F7.4)

| Workflow | Gatilho | Gate |
|---|---|---|
| `ci-cd` | PR → fmt/validate/checkov + **plan comentado**; push `develop` → apply | `ENABLE_OIDC_CD=true` + env `homolog` + `AWS_ROLE_ARN` |
| `db-init` | `workflow_dispatch` (`confirm=run-db-init`) | env `homolog` |
| `destroy` | `workflow_dispatch` (`confirm=destroy-homolog`) | env `homolog` |

Ordem destroy: `platform/` → `data/` (bootstrap/state permanece).

## Convenções

- Região `us-east-1`, tags `Project=fiapx`, `ManagedBy=terraform`
- Sem chaves IAM estáticas — só GitHub OIDC (ADR-013)
- Homolog efêmera: `destroy` + `ENABLE_OIDC_CD=false` após a demo
