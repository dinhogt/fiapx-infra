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

## Roots

| Root | State key | Fase | Custo |
|---|---|---|---|
| `bootstrap/` | `bootstrap/terraform.tfstate` | F7.1 | mínimo (OIDC/IAM + state) |
| `data/` | `data/homolog/terraform.tfstate` | F7.2 | alto — só na janela |
| `platform/` | `platform/homolog/terraform.tfstate` | F7.3 | alto — só na janela |

## Convenções

- Região `us-east-1`, tags `Project=fiapx`, `ManagedBy=terraform`
- Sem chaves IAM estáticas — só GitHub OIDC (ADR-013)
- Homolog efêmera: `destroy` + `ENABLE_OIDC_CD=false` após a demo
