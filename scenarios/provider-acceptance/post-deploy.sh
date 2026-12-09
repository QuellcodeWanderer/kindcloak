#!/usr/bin/env bash
# provider-acceptance: create the "terraform" and "terraform-jwt" clients with
# the provider's own script, so the lab always matches what the tests expect.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
load_credentials
need curl jq
src="$(abspath "$PROVIDER_SRC")"
script="$src/scripts/create-terraform-client.sh"
[ -f "$script" ] || die "$script not found (set PROVIDER_SRC)"
base="http://localhost:${HTTP_PORT}"

token="$(curl -fsS -m 10 -d grant_type=client_credentials --data-urlencode "client_id=$TF_CLIENT_ID" \
  --data-urlencode "client_secret=$TF_CLIENT_SECRET" "$base/realms/master/protocol/openid-connect/token" 2>/dev/null |
  jq -r '.access_token // empty' 2>/dev/null || true)"
if [ -n "$token" ]; then
  # The client is only usable once the script got as far as the admin role and the
  # audience scope. It cannot run a second time: it creates the clients first.
  curl -fsS -m 10 -H "Authorization: Bearer $token" "$base/admin/realms/master" >/dev/null 2>&1 ||
    die "client '$TF_CLIENT_ID' exists but may not use the admin API - create-terraform-client.sh did not finish. Run 'make reset' and deploy again."
  ok "client '$TF_CLIENT_ID' already exists"
  exit 0
fi

curl -fsS -m 10 -d grant_type=password -d client_id=admin-cli \
  --data-urlencode "username=$ADMIN_USERNAME" --data-urlencode "password=$ADMIN_PASSWORD" \
  "$base/realms/master/protocol/openid-connect/token" >/dev/null 2>&1 ||
  die "cannot log in as '$ADMIN_USERNAME'. This scenario needs an empty database: run 'make reset' and deploy again."

info "Running the provider's create-terraform-client.sh against $base"
# The upstream script hard-codes http://localhost:8080.
sed "s#http://localhost:8080#$base#g" "$script" | bash >/dev/null ||
  die "create-terraform-client.sh failed"
ok "clients 'terraform' and 'terraform-jwt' created"
