#!/usr/bin/env bash
# Prepara Variables/Environments no GitHub sem criar infra AWS e sem gravar secrets.
# Secrets (AWS_ROLE_ARN, SONAR_TOKEN) só via `gh secret set` com valor real — nunca no repo.
#
# Uso: ./scripts/prepare-github-config.sh
set -euo pipefail

ORG="${GITHUB_ORG:-dinhogt}"
REPOS=(
  fiapx-infra
  fiapx-auth-service
  fiapx-video-service
  fiapx-video-worker
  fiapx-notification-service
)

if ! command -v gh >/dev/null 2>&1; then
  echo "gh CLI obrigatório" >&2
  exit 1
fi

echo "ORG=${ORG}"
echo "Definindo ENABLE_OIDC_CD=false e environment homolog (CD desligado por padrão)."
echo

for repo in "${REPOS[@]}"; do
  full="${ORG}/${repo}"
  echo "--- ${full}"

  gh variable set ENABLE_OIDC_CD --repo "${full}" --body false

  # Environment com proteção: CD exige aprovação humana (ADR-013).
  if gh api "repos/${full}/environments/homolog" --silent 2>/dev/null; then
    echo "  environment homolog: já existe"
  else
    gh api \
      --method PUT \
      "repos/${full}/environments/homolog" \
      --silent \
      || echo "  AVISO: não foi possível criar environment homolog (permissão/plano)."
    echo "  environment homolog: criado (configure reviewers na UI se disponível)"
  fi

  echo "  secrets presentes:"
  gh secret list --repo "${full}" | sed 's/^/    /' || true
  echo
done

cat <<'EOF'
Pronto. CD AWS permanece OFF (ENABLE_OIDC_CD=false).

Próximos passos (quando for subir homolog — custo AWS):
  1) 🛑 scripts/bootstrap-state.sh
  2) 🛑 bootstrap/ terraform apply
  3) gh secret set AWS_ROLE_ARN -R <org>/<repo>   # ARN do output, um por repo
  4) (F0.3) gh secret set SONAR_TOKEN -R <org>/<svc>
  5) Só na janela: ENABLE_OIDC_CD=true → apply data/platform → demo → destroy → false

Inventário: docs/github-config.md
EOF
