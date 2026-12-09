#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

cat <<EOF2
  Replicas        $(k -n "$NAMESPACE" get deployment "$RELEASE" -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo '?') Keycloak pod(s) ready
  PostgreSQL      $(k -n "$NAMESPACE" get cluster.postgresql.cnpg.io "$RELEASE-db" -o jsonpath='{.status.readyInstances}/{.spec.instances} instance(s) ready, primary {.status.currentPrimary}' 2>/dev/null || echo '?')
EOF2
