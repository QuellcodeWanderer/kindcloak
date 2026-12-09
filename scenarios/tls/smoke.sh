#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
# tls: Keycloak behind a TLS-terminating proxy, and Keycloak terminating TLS itself with
# an optional client certificate.
tls="$STATE/tls"
path=/realms/master/.well-known/openid-configuration

# Edge TLS through Traefik; the mtls scenario runs the same check.
bash "$ROOT/scenarios/tls/edge-tls-check.sh"

need openssl
# Keycloak must ask for a client certificate and name the lab CA as the one it accepts;
# both requests below would also succeed if it did not ask at all. TLS 1.2, because the
# openssl of macOS (LibreSSL) does not print the names it is sent in a TLS 1.3 handshake.
handshake="$(openssl s_client -tls1_2 -connect "localhost:${MTLS_PORT}" -servername localhost </dev/null 2>&1 || true)"
case "$handshake" in
  *"Acceptable client certificate CA names"*"kindcloak lab CA"*) ;;
  *) die "Keycloak does not ask for a client certificate from the lab CA on port $MTLS_PORT" ;;
esac

# Direct TLS: the client certificate is optional here, so both requests must succeed.
curl -fsS -m 10 --cacert "$tls/ca.crt" "https://localhost:${MTLS_PORT}${path}" >/dev/null ||
  die "Keycloak does not answer on https://localhost:${MTLS_PORT}"
curl -fsS -m 10 --cacert "$tls/ca.crt" --cert "$tls/client.crt" --key "$tls/client.key" \
  "https://localhost:${MTLS_PORT}${path}" >/dev/null ||
  die "TLS handshake with the client certificate failed on port $MTLS_PORT"
ok "direct TLS asks for a lab client certificate and works with and without one"
