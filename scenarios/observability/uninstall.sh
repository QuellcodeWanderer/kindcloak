#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
need helm

# What is not there is fine; anything else that goes wrong stops 'make undeploy' before
# it forgets the scenario.
k -n monitoring delete deployment,service jaeger --ignore-not-found >/dev/null
k -n monitoring delete service jaeger-ui --ignore-not-found >/dev/null
helm uninstall monitoring --namespace monitoring --ignore-not-found >/dev/null
k delete namespace monitoring --ignore-not-found >/dev/null
# The operator creates this Service for the kubelet metrics and leaves it behind. Its
# Endpoints go with it; naming them here would only earn a deprecation warning.
k -n kube-system delete service monitoring-kube-prometheus-kubelet --ignore-not-found >/dev/null
ok "monitoring stack removed"
