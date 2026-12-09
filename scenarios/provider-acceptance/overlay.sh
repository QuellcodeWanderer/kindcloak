#!/usr/bin/env bash
# provider-acceptance: bake what the acceptance tests expect inside the server
# into the image - two example provider JARs, the test data and a keystore.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
stage="$1"
src="$(abspath "$PROVIDER_SRC")"
[ -d "$src/provider/testdata" ] || die "no terraform-provider-keycloak source tree at $src (set PROVIDER_SRC)"

federation_jar="$src/custom-user-federation-example/build/libs/custom-user-federation-example-all.jar"
policy_jar="$src/custom-authz-policy-example/build/keycloak-authz-policy-example.jar"
if [ ! -f "$federation_jar" ]; then
  info "Building the example user federation provider (Gradle)"
  (cd "$src" && make user-federation-example) >&2
fi
if [ ! -f "$policy_jar" ]; then
  info "Building the example authorization policy"
  (cd "$src" && make authz-policy-example) >&2
fi

cp "$federation_jar" "$policy_jar" "$stage/providers/"
mkdir -p "$stage/extra/testdata" "$stage/data/tf-acc-keystore"
cp -R "$src/provider/testdata/." "$stage/extra/testdata/"
cp -R "$src/provider/testdata/tf-acc-keystore/." "$stage/data/tf-acc-keystore/"
