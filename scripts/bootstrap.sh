#!/usr/bin/env bash
# Create (or update) the service-account client Terraform authenticates with.
# Runs kcadm.sh inside the Keycloak pod, so the host needs neither curl nor jq.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

require_cluster
load_credentials

POD="$(keycloak_pod)"
[ -n "$POD" ] || die "no ready Keycloak pod found in namespace $NAMESPACE"
KCADM_CONFIG=/tmp/kindcloak-kcadm.config

kcadm() {
  k -n "$NAMESPACE" exec "$POD" -c keycloak -- /opt/keycloak/bin/kcadm.sh "$@" --config "$KCADM_CONFIG"
}
# The kcadm config holds admin tokens; remove it on every exit, also on errors.
errors="$(mktemp "${TMPDIR:-/tmp}/kindcloak-kcadm.XXXXXX")"
trap 'rm -f "$errors"; k -n "$NAMESPACE" exec "$POD" -c keycloak -- rm -f "$KCADM_CONFIG" >/dev/null 2>&1 || true' EXIT

info "Creating Terraform client '$TF_CLIENT_ID' in the master realm"
# What kcadm says is shown: a wrong password is only one of the reasons a login fails.
if ! kcadm config credentials --server http://localhost:8080 --realm master \
  --user "$ADMIN_USERNAME" --password "$ADMIN_PASSWORD" >"$errors" 2>&1; then
  tail -5 "$errors" >&2
  die "cannot log in as '$ADMIN_USERNAME'. If you changed the admin credentials: the admin user is only created on the first start of an empty database, and 'make reset deploy' starts from one."
fi

id="$(kcadm get clients -r master -q "clientId=$TF_CLIENT_ID" --fields id --format csv --noquotes 2>/dev/null | tr -d '\r' | awk 'NR == 1')" ||
  die "cannot list the clients of the master realm"
if [ -z "$id" ]; then
  if ! id="$(kcadm create clients -r master -i \
    -s "clientId=$TF_CLIENT_ID" \
    -s "name=$TF_CLIENT_ID" \
    -s "description=Created by kindcloak for Terraform" \
    -s enabled=true \
    -s publicClient=false \
    -s clientAuthenticatorType=client-secret \
    -s "secret=$TF_CLIENT_SECRET" \
    -s serviceAccountsEnabled=true \
    -s standardFlowEnabled=false \
    -s directAccessGrantsEnabled=false 2>"$errors" | tr -d '\r')" || [ -z "$id" ]; then
    tail -5 "$errors" >&2
    die "could not create client '$TF_CLIENT_ID'"
  fi
else
  kcadm update "clients/$id" -r master -s "secret=$TF_CLIENT_SECRET" >/dev/null
fi

kcadm add-roles -r master --uusername "service-account-$TF_CLIENT_ID" --rolename admin >/dev/null

# Newer Keycloak versions only accept Admin API tokens that carry the audience
# added by the built-in kc-admin-api client scope.
scope="$(kcadm get client-scopes -r master --fields id,name --format csv --noquotes 2>/dev/null |
  tr -d '\r' | awk -F, '$2 == "kc-admin-api" && !found { print $1; found = 1 }')" ||
  die "cannot list the client scopes of the master realm"
if [ -n "$scope" ]; then
  kcadm update "clients/$id/default-client-scopes/$scope" -r master -b '{}' >/dev/null
fi

ok "client '$TF_CLIENT_ID' can manage Keycloak (credentials: ${STATE#"$ROOT"/}/credentials.env)"
