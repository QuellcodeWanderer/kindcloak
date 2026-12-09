#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

cat <<EOF2
  Grafana         http://localhost:${GRAFANA_PORT}   (admin / admin, dashboards in folder "Keycloak")
  Prometheus      http://localhost:${PROMETHEUS_PORT}
  Jaeger          http://localhost:${JAEGER_PORT}
EOF2
