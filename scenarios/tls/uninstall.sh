#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
need helm

# What is not there is fine; anything else that goes wrong stops 'make undeploy' before
# it forgets the scenario. The custom resources only exist while their definitions do.
if k get crd tlsstores.traefik.io >/dev/null 2>&1; then
  k -n "$NAMESPACE" delete tlsstores.traefik.io default --ignore-not-found >/dev/null
fi
if k get crd certificates.cert-manager.io >/dev/null 2>&1; then
  k -n "$NAMESPACE" delete certificates.cert-manager.io keycloak-tls keycloak-client --ignore-not-found >/dev/null
  k delete clusterissuers.cert-manager.io kindcloak-ca kindcloak-selfsigned --ignore-not-found >/dev/null
fi
k -n "$NAMESPACE" delete secret keycloak-tls keycloak-client-tls --ignore-not-found >/dev/null
helm uninstall traefik --namespace traefik --ignore-not-found >/dev/null
helm uninstall cert-manager --namespace cert-manager --ignore-not-found >/dev/null
k delete namespace traefik cert-manager --ignore-not-found >/dev/null
rm -rf "$STATE/tls"
ok "Traefik and cert-manager removed"
