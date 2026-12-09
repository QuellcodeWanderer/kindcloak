#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
# mtls: like tls, but Keycloak requires a client certificate on its direct TLS port.
tls="$STATE/tls"
path=/realms/master/.well-known/openid-configuration

# Edge TLS through Traefik: the same check as in the tls scenario.
bash "$ROOT/scenarios/tls/edge-tls-check.sh"

# Direct TLS: the lab's client certificate must be accepted, a request without one refused.
curl -fsS -m 10 --cacert "$tls/ca.crt" --cert "$tls/client.crt" --key "$tls/client.key" \
  "https://localhost:${MTLS_PORT}${path}" >/dev/null ||
  die "TLS handshake with the client certificate failed on port $MTLS_PORT"
if curl -fsS -m 10 --cacert "$tls/ca.crt" "https://localhost:${MTLS_PORT}${path}" >/dev/null 2>&1; then
  die "Keycloak accepts requests without a client certificate on port $MTLS_PORT"
fi
ok "direct TLS accepts the lab client certificate and rejects requests without one"

# Only the lab CA may be trusted. The cluster's admin client certificate is signed by
# the cluster CA, which Keycloak must not trust for client certificates.
foreign="$(mktemp -d "${TMPDIR:-/tmp}/kindcloak-foreign.XXXXXX")"
chmod 700 "$foreign"
trap 'rm -rf "$foreign"' EXIT
k config view --raw -o jsonpath='{.users[0].user.client-certificate-data}' | base64 -d >"$foreign/c.crt"
k config view --raw -o jsonpath='{.users[0].user.client-key-data}' | base64 -d >"$foreign/c.key"
chmod 600 "$foreign/c.key"
if curl -fsS -m 10 --cacert "$tls/ca.crt" --cert "$foreign/c.crt" --key "$foreign/c.key" \
  "https://localhost:${MTLS_PORT}${path}" >/dev/null 2>&1; then
  die "Keycloak accepts a client certificate that the lab CA did not sign on port $MTLS_PORT"
fi
ok "direct TLS rejects client certificates from other CAs"
