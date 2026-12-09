#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
# observability: Grafana, Prometheus and Jaeger answer, and Prometheus actually collects
# Keycloak's metrics – which proves the ServiceMonitor and the management port line up.

curl -fsS -m 10 "http://localhost:${GRAFANA_PORT}/api/health" >/dev/null ||
  die "Grafana does not answer on port $GRAFANA_PORT"
ok "Grafana answers on port $GRAFANA_PORT"

# The Keycloak dashboards are loaded, and the placeholder for their data source was
# replaced: with "${DS_PROMETHEUS}" left in them, every panel shows an error.
grafana="http://localhost:${GRAFANA_PORT}"
uids="$(curl -fsS -m 10 "$grafana/api/search?type=dash-db&query=Keycloak" |
  tr ',' '\n' | sed -n 's/^.*"uid":"\([^"]*\)".*$/\1/p')" ||
  die "Grafana does not list its dashboards"
[ -n "$uids" ] || die "Grafana has no Keycloak dashboard (see the init container of the Grafana pod)"
for uid in $uids; do
  dashboard="$(curl -fsS -m 10 "$grafana/api/dashboards/uid/$uid")" ||
    die "Grafana does not return the dashboard $uid"
  # shellcheck disable=SC2016
  case "$dashboard" in
    *'${DS_'*) die "the Keycloak dashboard $uid names a data source that was not filled in (\${DS_...})" ;;
  esac
done
ok "Keycloak dashboards are loaded and use the Prometheus data source"

# Prometheus needs a scrape interval or two before the target shows up.
tries=0
until curl -fsS -m 10 "http://localhost:${PROMETHEUS_PORT}/api/v1/query?query=up%7Bnamespace%3D%22${NAMESPACE}%22%7D" |
  grep '"value":\[[0-9.]*,"1"\]' >/dev/null; do
  tries=$((tries + 1))
  [ "$tries" -lt 24 ] || die "Prometheus does not scrape Keycloak (no 'up' series for namespace $NAMESPACE)"
  sleep 5
done
ok "Prometheus scrapes Keycloak"

curl -fsS -m 10 "http://localhost:${JAEGER_PORT}/api/v3/services" >/dev/null ||
  die "Jaeger does not answer on port $JAEGER_PORT"
ok "Jaeger answers on port $JAEGER_PORT"

# Traces must actually arrive: send a request to Keycloak, then wait for its service.
tries=0
until curl -fsS -m 10 "http://localhost:${JAEGER_PORT}/api/v3/services" | grep '"keycloak"' >/dev/null; do
  curl -fsS -m 10 "http://localhost:${HTTP_PORT}/realms/master" >/dev/null 2>&1 || true
  tries=$((tries + 1))
  [ "$tries" -lt 24 ] || die "Jaeger has no traces from Keycloak (check tracing.endpoint)"
  sleep 5
done
ok "Jaeger receives traces from Keycloak"
