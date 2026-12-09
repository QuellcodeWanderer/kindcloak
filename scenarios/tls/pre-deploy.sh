#!/usr/bin/env bash
# tls: cert-manager with a private CA, Traefik as TLS-terminating ingress controller.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
here="$ROOT/scenarios/tls"
need helm

info "Installing cert-manager $CERT_MANAGER_VERSION"
helm upgrade --install cert-manager oci://quay.io/jetstack/charts/cert-manager \
  --version "$CERT_MANAGER_VERSION" --namespace cert-manager --create-namespace \
  --set crds.enabled=true --wait --timeout 5m >/dev/null

info "Installing Traefik (chart $TRAEFIK_CHART_VERSION)"
helm upgrade --install traefik oci://ghcr.io/traefik/helm/traefik \
  --version "$TRAEFIK_CHART_VERSION" --namespace traefik --create-namespace \
  -f "$here/traefik-values.yaml" --wait --timeout 5m >/dev/null

info "Issuing certificates from the lab CA"
sed -e "s#__NAMESPACE__#$NAMESPACE#g" -e "s#__RELEASE__#$RELEASE#g" "$here/manifests.yaml" |
  k apply -f - >/dev/null
k -n cert-manager wait --for=condition=Ready certificate/kindcloak-ca --timeout=120s >/dev/null
k -n "$NAMESPACE" wait --for=condition=Ready certificate/keycloak-tls certificate/keycloak-client --timeout=120s >/dev/null

# Hand the CA and the client certificate to tools on the host.
mkdir -p "$STATE/tls"
secret_file() {
  k -n "$NAMESPACE" get secret "$1" -o "jsonpath={.data.$2}" | base64 -d >"$STATE/tls/$3"
}
secret_file keycloak-tls 'ca\.crt' ca.crt
secret_file keycloak-client-tls 'tls\.crt' client.crt
# The key is private from the first byte on, not only after a chmod.
(umask 077 && secret_file keycloak-client-tls 'tls\.key' client.key)
chmod 600 "$STATE/tls/client.key"
ok "CA and client certificate exported to ${STATE#"$ROOT"/}/tls/"
