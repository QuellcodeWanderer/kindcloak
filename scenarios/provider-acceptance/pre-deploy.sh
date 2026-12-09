#!/usr/bin/env bash
# provider-acceptance: many tests point Keycloak at ldap://openldap.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

case " $SCENARIOS " in
  *" ldap-mail "*) ;; # already taken care of
  *) bash "$ROOT/scenarios/ldap-mail/pre-deploy.sh" ;;
esac
