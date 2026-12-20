# GitHub Secrets e Variables (FIAP X)

Nenhum segredo entra no Git. Valores reais só em **GitHub Secrets** / **Variables** / **Environments**. Este arquivo lista o inventário; os placeholders são fictícios.

## Política de custo (D22)

| Flag | Onde | Valor padrão | Efeito |
|---|---|---|---|
| `ENABLE_OIDC_CD` | Variable do repo | `false` | CD/deploy AWS **desligado**. Suba para `true` só na janela de homolog. |

Homolog é efêmera: apply → demo → `destroy`. Fora da janela, mantenha `ENABLE_OIDC_CD=false` e **zero** roots `data/`/`platform/` aplicados.

## Por repositório

### Todos os serviços (`auth`, `video`, `video-worker`, `notification`)

| Nome | Tipo | Quando preencher | Uso |
|---|---|---|---|
| `SONAR_TOKEN` | Secret | F0.3 | Quality gate SonarCloud (CI já ignora se vazio) |
| `AWS_ROLE_ARN` | Secret | Após `bootstrap/` apply | `arn:aws:iam::ACCOUNT:role/gha-fiapx-<svc>` |
| `ENABLE_OIDC_CD` | Variable | Já: `false` | Gate do job `deploy-homolog` |
| Environment `homolog` | Environment | Antes do 1º deploy | Aprovação manual no CD (ADR-013) |

### `fiapx-infra`

| Nome | Tipo | Quando preencher | Uso |
|---|---|---|---|
| `AWS_ROLE_ARN` | Secret | Após `bootstrap/` apply | `arn:aws:iam::ACCOUNT:role/gha-fiapx-infra` |
| `ENABLE_OIDC_CD` | Variable | Já: `false` | Gate do job `apply` no `ci-cd` |
| `TF_STATE_BUCKET` | Variable (opc.) | Após bootstrap-state | Override do bucket `fiapx-tfstate-<acct>` |
| `SES_FROM_EMAIL` | Variable | Já: remetente verificado no SES (F7.6) | `TF_VAR_ses_from_email` → `EMAIL_FROM` do notification e escopo da IRSA SES |
| Environment `homolog` | Environment | Antes do 1º apply | Reviewers obrigatórios |

Workflows: `ci-cd` (plan em PR + apply), `db-init`, `destroy` — ver README.

Não use `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` no GitHub (ADR-013: só OIDC).

## Ordem segura (janela de homolog)

1. `aws login` (máquina local, só bootstrap one-shot).
2. 🛑 `./scripts/bootstrap-state.sh` → bucket + lock (custo ~zero).
3. 🛑 `cd bootstrap && terraform apply` → OIDC + roles.
4. Preencher `AWS_ROLE_ARN` em cada repo com o output (via `gh secret set` ou UI).
5. Implementar/aplicar `data/` → `platform/` (F7.2–F7.5) só nessa janela.
6. `ENABLE_OIDC_CD=true` nos repos necessários.
7. Após a demo: `destroy` + `ENABLE_OIDC_CD=false` de novo.

## Comandos (sem valores reais no shell history se usar stdin)

```bash
# Variable de segurança (pode rodar agora)
./scripts/prepare-github-config.sh

# Depois do apply de bootstrap/ (exemplo — ARN vem do terraform output):
# printf '%s' 'arn:aws:iam::111111111111:role/gha-fiapx-infra' \
#   | gh secret set AWS_ROLE_ARN -R dinhogt/fiapx-infra

# Ligar CD só na janela:
# gh variable set ENABLE_OIDC_CD -R dinhogt/fiapx-infra --body true
```

## Verificação

```bash
for r in fiapx-infra fiapx-auth-service fiapx-video-service fiapx-video-worker fiapx-notification-service; do
  echo "=== $r ==="
  gh variable list -R "dinhogt/$r"
  gh secret list -R "dinhogt/$r"
done
```
