#!/usr/bin/env bash
# Minimal end-to-end check of a running lab: is Keycloak up, reachable from the host on
# its fixed ports, and usable by Terraform? Each active scenario then adds its own checks
# (scenarios/<name>/smoke.sh). The first failing check stops the run.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need curl
require_cluster
load_credentials

check() {
  local what="$1"
  shift
  if "$@" >/dev/null 2>&1; then ok "$what"; else die "$what - FAILED"; fi
}

# Kubernetes' view: enough pods are ready, no rollout is stuck.
check "Keycloak deployment is available" \
  k -n "$NAMESPACE" wait --for=condition=Available "deployment/$RELEASE" --timeout=10s
# The management interface, as the probes and monitoring see it.
check "health endpoint answers on port $MGMT_PORT" \
  curl -fsS -m 10 "http://localhost:${MGMT_PORT}/health/ready"
# The way a browser or a client reaches Keycloak: host port -> NodePort -> Service -> pod.
check "OpenID configuration of the master realm is served on port $HTTP_PORT" \
  curl -fsS -m 10 "http://localhost:${HTTP_PORT}/realms/master/.well-known/openid-configuration"
# The client Terraform uses exists and its secret matches .kindcloak/credentials.env.
if [ "$BOOTSTRAP" != none ]; then
  check "Terraform client '$TF_CLIENT_ID' can get a token" \
    curl -fsS -m 10 \
    -d grant_type=client_credentials \
    --data-urlencode "client_id=$TF_CLIENT_ID" --data-urlencode "client_secret=$TF_CLIENT_SECRET" \
    "http://localhost:${HTTP_PORT}/realms/master/protocol/openid-connect/token"
fi

run_hooks smoke
ok "smoke test passed"
