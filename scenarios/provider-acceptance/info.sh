#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

cat <<EOF2
  Acceptance      make provider-testacc TESTARGS="-run TestAccKeycloakRealm_basic"
                  (Keycloak runs in dev mode with the provider's test fixtures baked in)
EOF2
