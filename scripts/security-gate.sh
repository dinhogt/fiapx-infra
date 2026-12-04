#!/usr/bin/env bash
# Security gate do fiapx-infra (B15): bloqueia .env, tfstate e chaves versionadas.
set -euo pipefail

fail=0

echo "== Blocked path patterns (tracked) =="
if git ls-files | grep -E '(^|/)\.env$|\.env\.local$|\.tfstate$|\.tfstate\.[0-9]+$|\.pem$|\.key$' >/dev/null; then
  echo "FAIL: tracked secret-like files:"
  git ls-files | grep -E '(^|/)\.env$|\.env\.local$|\.tfstate$|\.tfstate\.[0-9]+$|\.pem$|\.key$' || true
  fail=1
else
  echo "OK: no blocked tracked files"
fi

echo "== backend.hcl / *.tfvars must not be tracked =="
if git ls-files | grep -E '(^|/)backend\.hcl$|\.tfvars$' | grep -v '\.tfvars\.example$' >/dev/null; then
  echo "FAIL: tracked backend.hcl or tfvars:"
  git ls-files | grep -E '(^|/)backend\.hcl$|\.tfvars$' | grep -v '\.tfvars\.example$' || true
  fail=1
else
  echo "OK"
fi

if [[ "${fail}" -ne 0 ]]; then
  echo "security-gate FAILED"
  exit 1
fi

echo "security-gate OK"
