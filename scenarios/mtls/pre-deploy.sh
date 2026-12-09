#!/usr/bin/env bash
# mtls: the same CA, proxy and certificates as the tls scenario; only Keycloak's
# client-certificate setting differs (values.yaml).
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

case " $SCENARIOS " in
  *" tls "*) die "the scenarios tls and mtls exclude each other - pick one" ;;
esac
bash "$ROOT/scenarios/tls/pre-deploy.sh"
