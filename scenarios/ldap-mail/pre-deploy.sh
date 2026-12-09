#!/usr/bin/env bash
# ldap-mail: OpenLDAP (Service "openldap") and Mailpit next to Keycloak.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
here="$ROOT/scenarios/ldap-mail"

sed -e "s#__OPENLDAP_IMAGE__#$OPENLDAP_IMAGE#" -e "s#__MAILPIT_IMAGE__#$MAILPIT_IMAGE#" "$here/manifests.yaml" |
  k -n "$NAMESPACE" apply -f - >/dev/null
k -n "$NAMESPACE" rollout status deployment/openldap --timeout=300s >/dev/null
k -n "$NAMESPACE" rollout status deployment/mailpit --timeout=300s >/dev/null
ok "OpenLDAP and Mailpit are running"
