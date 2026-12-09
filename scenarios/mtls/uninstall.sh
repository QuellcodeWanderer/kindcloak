#!/usr/bin/env bash
# mtls: remove what pre-deploy.sh borrowed from the tls scenario.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

bash "$ROOT/scenarios/tls/uninstall.sh"
