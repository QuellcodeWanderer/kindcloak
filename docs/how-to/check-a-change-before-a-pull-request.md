# How to check your change before you open a pull request

Use this while you work on Keycloak or terraform-provider-keycloak and want to know that
your change works in a real deployment – not only in the project's own tests – before you
open the pull request.

## A change to Keycloak

1. **Run your working copy in the cluster.** `make kc` builds the source tree in
   `KEYCLOAK_SRC` (default `../keycloak`) and rolls it out. A build from `main` needs an
   empty database; see [Switch between Keycloak versions](switch-keycloak-version.md).

   ```bash
   make reset
   make kc
   ```

2. **Iterate on single modules.** After a change in a module, put just that module into
   the running image:

   ```bash
   make kc-patch MODULES=services
   ```

   See [Iterate quickly on a Java change](iterate-on-a-keycloak-change.md) for when a full
   `make kc` is needed instead.

3. **Recreate the setup your change is about.** Add the scenarios it needs, and the
   options or features it touches:

   ```bash
   make deploy SCENARIOS="tls observability"
   make deploy KEYCLOAK_EXTRA_ARGS="--spi-events-listener--jboss-logging--success-level=info"
   ```

   The scenarios are remembered; `KEYCLOAK_EXTRA_ARGS` only applies to the command it is
   given to. Put it into `config/local.env` to keep it for the next `make kc-patch`.
   Features go into `KEYCLOAK_FEATURES`; see [Configuration](../reference/configuration.md).
   If the setup is not covered, [write your own scenario](write-a-scenario.md).

4. **Look inside when it misbehaves.** Attach your IDE as described in
   [Debug Keycloak with your IDE](debug-keycloak.md); `make diagnose` collects logs and
   events.

5. **Check that Terraform still manages it.** The provider is the strictest client of the
   admin API. Apply the demo configuration, then plan again – a second plan must show no
   changes:

   ```bash
   make tf-apply
   make tf ARGS="plan -detailed-exitcode"
   ```

   For the provider's full acceptance suite against your build, see
   [Run the provider's acceptance tests](run-provider-acceptance-tests.md).

## A change to the provider

1. **Build your working copy** from `PROVIDER_SRC` (default
   `../terraform-provider-keycloak`) and use it with `PROVIDER=local`:

   ```bash
   make provider-build
   make tf-apply PROVIDER=local
   make tf ARGS="plan -detailed-exitcode" PROVIDER=local
   ```

2. **Compare with the release.** Without `PROVIDER=local` the released provider runs
   against the same Keycloak and the same state; `PROVIDER_VERSION` pins an older release.
   See [Use a locally built provider](use-a-local-provider-build.md).

3. **Run the acceptance tests of the resources you touched.** `TESTARGS` takes the test
   names as one regular expression:

   ```bash
   make provider-testacc TESTARGS="-run TestAccKeycloakRealmKeystore"
   ```

   See [Run the provider's acceptance tests](run-provider-acceptance-tests.md) for the
   scenario this needs.

4. **Test against an unreleased Keycloak** if your change depends on one: run a
   Keycloak pull request or your own Keycloak working copy as above, then the provider
   against it.

## Afterwards

Go back to the released Keycloak on an empty database:

```bash
make reset
make kc-release
```

## Related

- [Test a Keycloak change](../tutorials/02-test-a-keycloak-change.md) and
  [Test a provider change](../tutorials/03-test-a-provider-change.md) – the same loops,
  step by step.
- [Build Keycloak from source and run it](build-keycloak-from-source.md) – also how to
  run somebody else's pull request with `make kc-pr`.
