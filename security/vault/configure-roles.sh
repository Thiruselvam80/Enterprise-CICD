#!/usr/bin/env sh
# Run by a Vault administrator after configuring the Kubernetes auth backend.
set -eu
: "${VAULT_ADDR:?Set the TLS Vault address}"
case "$VAULT_ADDR" in https://*) ;; *) exit 1 ;; esac
cd "$(dirname "$0")"
bind() {
  vault policy write "enterprise-$1" "$1.hcl"
  vault write "auth/kubernetes/role/enterprise-$1" \
    bound_service_account_names=vault-reader \
    bound_service_account_namespaces="$2" \
    audience=vault policies="enterprise-$1" ttl=15m
}
bind applications apps-prod
bind monitoring observability-system
