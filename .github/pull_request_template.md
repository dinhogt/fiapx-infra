## Summary
<!-- O que muda e por quê -->

## Checklist
- [ ] `terraform fmt` / `validate` nos roots afetados
- [ ] Sem segredos (`.env`, `backend.hcl`, `*.tfvars`)
- [ ] checkov revisado (skips só com justificativa em `.checkov.yaml`)
- [ ] Plan comentado no PR (job `plan`)
- [ ] Sem `apply`/`destroy` acidental (ENABLE_OIDC_CD)

## Roots tocados
- [ ] bootstrap/
- [ ] data/
- [ ] platform/
- [ ] workflows / k8s / scripts
