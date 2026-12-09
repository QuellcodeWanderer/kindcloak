#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

cat <<EOF2
  HTTPS (proxy)   https://localhost:${HTTPS_PORT}   TLS ends at Traefik
  HTTPS (direct)  https://localhost:${MTLS_PORT}   TLS ends at Keycloak, client certificate required
  CA certificate  ${STATE}/tls/ca.crt
  Client cert     ${STATE}/tls/client.crt, client.key
  Terraform       make tf-plan KINDCLOAK_URL=https://localhost:${HTTPS_PORT}
EOF2
