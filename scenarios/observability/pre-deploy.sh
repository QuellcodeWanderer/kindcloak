#!/usr/bin/env bash
# observability: Prometheus operator, Prometheus, Grafana and Jaeger in namespace "monitoring".
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
here="$ROOT/scenarios/observability"
need helm

info "Installing kube-prometheus-stack $KUBE_PROMETHEUS_STACK_VERSION (Prometheus + Grafana)"
sed -e "s#__KEYCLOAK_DASHBOARDS_REF__#$KEYCLOAK_DASHBOARDS_REF#g" "$here/kube-prometheus-stack-values.yaml" |
  helm upgrade --install monitoring oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack \
    --version "$KUBE_PROMETHEUS_STACK_VERSION" --namespace monitoring --create-namespace \
    -f - --wait --timeout 10m >/dev/null

sed -e "s#__JAEGER_IMAGE__#$JAEGER_IMAGE#" "$here/jaeger.yaml" | k -n monitoring apply -f - >/dev/null
k -n monitoring rollout status deployment/jaeger --timeout=300s >/dev/null
ok "Prometheus, Grafana and Jaeger are running"
