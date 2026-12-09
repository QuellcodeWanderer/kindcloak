#!/usr/bin/env bash
# provider-acceptance: remove the OpenLDAP part that pre-deploy.sh borrowed from ldap-mail.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

case " $SCENARIOS " in
  *" ldap-mail "*) ;; # ldap-mail removes it itself
  *) bash "$ROOT/scenarios/ldap-mail/uninstall.sh" ;;
esac
