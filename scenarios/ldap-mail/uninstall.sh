#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

k -n "$NAMESPACE" delete deployment,service openldap mailpit --ignore-not-found >/dev/null
k -n "$NAMESPACE" delete service mailpit-ui --ignore-not-found >/dev/null
ok "OpenLDAP and Mailpit removed"
