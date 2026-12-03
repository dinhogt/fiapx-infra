#!/usr/bin/env bash
# Bootstrap one-shot do state remoto (ADR-013 / B8).
# Cria S3 `fiapx-tfstate-<accountId>` (versioning + SSE + public block) e
# DynamoDB `fiapx-tflock` (PAY_PER_REQUEST, LockID).
#
# 🛑 Gera custo mínimo na AWS — rodar só com aprovação explícita (AGENTS.md).
#
# Uso:
#   ./scripts/bootstrap-state.sh [region]
#   STATE_ADMIN_ROLE_ARNS='arn:aws:iam::ACCOUNT:role/gha-fiapx-infra,...' ./scripts/bootstrap-state.sh
set -euo pipefail

REGION="${1:-us-east-1}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="fiapx-tfstate-${ACCOUNT_ID}"
TABLE="fiapx-tflock"
# Uma ou mais roles (CSV) autorizadas a ler/escrever o state (tier-0).
STATE_ADMIN_ROLE_ARNS="${STATE_ADMIN_ROLE_ARNS:-}"

echo "Account: ${ACCOUNT_ID}"
echo "Region:  ${REGION}"
echo "Bucket:  ${BUCKET}"
echo "Lock:    ${TABLE}"

if aws s3api head-bucket --bucket "${BUCKET}" 2>/dev/null; then
  echo "Bucket já existe: ${BUCKET}"
else
  if [[ "${REGION}" == "us-east-1" ]]; then
    aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}"
  else
    aws s3api create-bucket \
      --bucket "${BUCKET}" \
      --region "${REGION}" \
      --create-bucket-configuration LocationConstraint="${REGION}"
  fi
  aws s3api put-bucket-versioning \
    --bucket "${BUCKET}" \
    --versioning-configuration Status=Enabled
  aws s3api put-bucket-encryption \
    --bucket "${BUCKET}" \
    --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
  aws s3api put-public-access-block \
    --bucket "${BUCKET}" \
    --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
  aws s3api put-bucket-tagging \
    --bucket "${BUCKET}" \
    --tagging 'TagSet=[{Key=Project,Value=fiapx},{Key=ManagedBy,Value=bootstrap-state}]'
  echo "Bucket criado: ${BUCKET}"
fi

if [[ -z "${STATE_ADMIN_ROLE_ARNS}" ]]; then
  echo "AVISO: STATE_ADMIN_ROLE_ARNS não definido — bucket policy NÃO aplicada."
  echo "Depois do apply de bootstrap/, reexecute com:"
  echo "  STATE_ADMIN_ROLE_ARNS=arn:aws:iam::${ACCOUNT_ID}:role/gha-fiapx-infra ./scripts/bootstrap-state.sh"
else
  # Monta array JSON de ARNs a partir de CSV
  IFS=',' read -r -a ROLE_ARR <<< "${STATE_ADMIN_ROLE_ARNS}"
  ARN_JSON=$(printf '"%s",' "${ROLE_ARR[@]}" | sed 's/,$//')
  POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyStateObjectAccessExceptAdminRoles",
      "Effect": "Deny",
      "Principal": "*",
      "Action": [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:GetObjectVersion",
        "s3:DeleteObjectVersion"
      ],
      "Resource": "arn:aws:s3:::${BUCKET}/*",
      "Condition": {
        "StringNotEquals": {
          "aws:PrincipalArn": [${ARN_JSON}]
        }
      }
    },
    {
      "Sid": "AllowAdminRoleListBucket",
      "Effect": "Allow",
      "Principal": { "AWS": [${ARN_JSON}] },
      "Action": ["s3:ListBucket", "s3:GetBucketLocation", "s3:ListBucketVersions"],
      "Resource": "arn:aws:s3:::${BUCKET}"
    },
    {
      "Sid": "AllowAdminRoleObjectRW",
      "Effect": "Allow",
      "Principal": { "AWS": [${ARN_JSON}] },
      "Action": [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:GetObjectVersion",
        "s3:DeleteObjectVersion"
      ],
      "Resource": "arn:aws:s3:::${BUCKET}/*"
    }
  ]
}
EOF
)
  aws s3api put-bucket-policy --bucket "${BUCKET}" --policy "${POLICY}"
  echo "Bucket policy aplicada (allow: ${STATE_ADMIN_ROLE_ARNS})"
fi

if aws dynamodb describe-table --table-name "${TABLE}" --region "${REGION}" >/dev/null 2>&1; then
  echo "Tabela DynamoDB já existe: ${TABLE}"
else
  aws dynamodb create-table \
    --table-name "${TABLE}" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "${REGION}" \
    --tags Key=Project,Value=fiapx Key=ManagedBy,Value=bootstrap-state
  aws dynamodb wait table-exists --table-name "${TABLE}" --region "${REGION}"
  echo "Tabela criada: ${TABLE}"
fi

cat <<EOF

Próximos passos (F7.1):
  cd bootstrap
  cp backend.hcl.example backend.hcl
  # edite bucket = "${BUCKET}"
  terraform init -backend-config=backend.hcl
  terraform plan
  # 🛑 terraform apply  → cria OIDC provider + roles gha-fiapx-*

Keys de state (F7.2+):
  bootstrap/terraform.tfstate
  data/homolog/terraform.tfstate
  platform/homolog/terraform.tfstate

EOF
