#!/usr/bin/env bash
# provider-acceptance: the directory answers, and the running Keycloak holds what the
# acceptance tests expect inside the server. The Terraform client is checked by
# scripts/smoke.sh.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

case " $SCENARIOS " in
  *" ldap-mail "*) ;; # checks OpenLDAP and Mailpit itself
  *) bash "$ROOT/scenarios/ldap-mail/smoke.sh" ;;
esac

pod="$(keycloak_pod)"
[ -n "$pod" ] || die "no ready Keycloak pod found in namespace $NAMESPACE"
for path in \
  providers/custom-user-federation-example-all.jar \
  providers/keycloak-authz-policy-example.jar \
  testdata \
  data/tf-acc-keystore; do
  k -n "$NAMESPACE" exec "$pod" -c keycloak -- test -e "/opt/keycloak/$path" 2>/dev/null ||
    die "/opt/keycloak/$path is missing in the Keycloak image - the overlay of this scenario was not applied"
done
ok "the Keycloak image holds the example providers, the test data and the test keystore"
