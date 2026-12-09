#!/usr/bin/env bash
# Edge TLS through Traefik, checked by the smoke tests of tls and mtls. Not a hook: it
# only runs when one of them calls it.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
tls="$STATE/tls"
path=/realms/master/.well-known/openid-configuration

# The issuer must carry the external https URL; a plain http://… issuer means Keycloak
# ignores the X-Forwarded-* headers of the proxy.
issuer="$(curl -fsS -m 10 --cacert "$tls/ca.crt" "https://localhost:${HTTPS_PORT}${path}" |
  sed -n 's/.*"issuer":"\([^"]*\)".*/\1/p')" ||
  die "Keycloak does not answer through the ingress on https://localhost:${HTTPS_PORT}"
case "$issuer" in
  "https://localhost:${HTTPS_PORT}/realms/master") ;;
  https://localhost | https://localhost[:/]* | http://* | '')
    die "unexpected issuer behind the proxy: '$issuer' (proxy headers are not honoured)"
    ;;
  # Another host name: the chart value 'hostname' fixes the issuer, whatever the proxy sends.
  https://*/realms/master) ;;
  *) die "unexpected issuer behind the proxy: '$issuer'" ;;
esac
ok "edge TLS works, issuer is $issuer"
