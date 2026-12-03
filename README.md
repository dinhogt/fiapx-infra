# fiapx-infra

Terraform da homolog FIAP X (ADR-013): roots `bootstrap/`, `data/` e `platform/`.

## F7.1 — State + OIDC

### 1. State remoto (S3 + DynamoDB lock)

```bash
# 🛑 Cria recursos AWS (custo mínimo). Requer AWS CLI autenticado.
./scripts/bootstrap-state.sh us-east-1
```

Bucket: `fiapx-tfstate-<accountId>` · Lock: `fiapx-tflock`.

### 2. Roles GitHub OIDC (1 por repo)

```bash
cd bootstrap
cp backend.hcl.example backend.hcl
# edite bucket = fiapx-tfstate-<accountId>
terraform init -backend-config=backend.hcl
terraform plan
# 🛑 terraform apply
```

Roles: `gha-fiapx-infra`, `gha-fiapx-auth-service`, `gha-fiapx-video-service`, `gha-fiapx-video-worker`, `gha-fiapx-notification-service`.

Configure o secret `AWS_ROLE_ARN` em cada repositório GitHub com o ARN do output.

### Verificação

```bash
cd bootstrap && terraform init -backend-config=backend.hcl
# Backend S3 + lock DynamoDB OK
```

## Próximos roots

| Root | State key | Fase |
|---|---|---|
| `bootstrap/` | `bootstrap/terraform.tfstate` | F7.1 |
| `data/` | `data/homolog/terraform.tfstate` | F7.2 |
| `platform/` | `platform/homolog/terraform.tfstate` | F7.3 |

## Convenções

- Região `us-east-1`, tags `Project=fiapx`, `ManagedBy=terraform`
- Sem chaves IAM estáticas — só OIDC (ADR-013)
- Homolog efêmera (D22): destroy manual após a demo
