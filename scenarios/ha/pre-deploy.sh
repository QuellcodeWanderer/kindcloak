#!/usr/bin/env bash
# ha: the CloudNativePG operator must exist before the chart creates a Cluster.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
need helm

# In dev mode Keycloak keeps its caches local: the replicas would run side by side
# instead of forming one cluster.
case " $SCENARIOS " in
  *" provider-acceptance "*) die "ha cannot be combined with provider-acceptance - it runs Keycloak in dev mode, where replicas do not form a cluster" ;;
esac
[ "$KEYCLOAK_COMMAND" != start-dev ] ||
  die "ha needs Keycloak in production mode - unset KEYCLOAK_COMMAND=start-dev"

info "Installing the CloudNativePG operator (chart $CNPG_CHART_VERSION)"
helm upgrade --install cloudnative-pg oci://ghcr.io/cloudnative-pg/charts/cloudnative-pg \
  --version "$CNPG_CHART_VERSION" --namespace cnpg-system --create-namespace \
  --wait --timeout 5m >/dev/null
ok "CloudNativePG operator is running"
