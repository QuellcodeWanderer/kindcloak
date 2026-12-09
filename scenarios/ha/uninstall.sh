#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
need helm

# What is not there is fine; anything else that goes wrong stops 'make undeploy' before
# it forgets the scenario.
helm uninstall cloudnative-pg --namespace cnpg-system --ignore-not-found >/dev/null
k delete namespace cnpg-system --ignore-not-found >/dev/null
ok "CloudNativePG operator removed"
