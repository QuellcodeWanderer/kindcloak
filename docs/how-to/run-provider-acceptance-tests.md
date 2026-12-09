# How to run the provider's acceptance tests

Use this to run the Go acceptance tests of terraform-provider-keycloak against the lab –
for example against a Keycloak version or build that the provider's own CI does not
cover.

## Prerequisites

- A provider source tree in `PROVIDER_SRC` (default `../terraform-provider-keycloak`).
- Go, `curl` and `jq` on your machine. `zip` and a JDK are needed the first time, to
  build the provider's two example JARs.
- The default host port: `HTTP_PORT=8080`. Parts of the test suite hard-code
  `http://localhost:8080`.

## 1. Start the lab with the acceptance scenario

The scenario needs an empty database, because it uses the admin credentials that the
tests hard-code.

```bash
make reset                                # skip on a new cluster
make up SCENARIOS=provider-acceptance
```

This starts Keycloak the way the provider's own test environment does:

- development mode with the features `preview` and `admin-fine-grained-authz:v2`,
- an image that contains the provider's two example JARs, its `testdata` directory and
  the test keystore,
- an OpenLDAP server reachable as `openldap`,
- the clients `terraform` and `terraform-jwt`, created by the provider's own
  `scripts/create-terraform-client.sh`.

## 2. Run tests

```bash
make provider-testacc TESTARGS="-run TestAccKeycloakLdapUserFederation_basic"
```

`TESTARGS` is passed to `go test`. A regular expression selects several tests:

```bash
make provider-testacc TESTARGS="-run TestAccKeycloakRealm|TestAccKeycloakOpenidClient_"
```

`TESTARGS` is split at spaces, and quotes inside it are passed on literally. Do not quote
the regular expression and do not use spaces in it: `-run 'TestAcc…'` matches no test,
and `go test` still reports `ok` with `[no tests to run]`.

Without `TESTARGS` the whole suite runs: about 30 minutes on an Apple Silicon Mac with
the default `TEST_PARALLEL=4`. With the default features, the tests for resources that
need fine-grained admin permissions v1 are skipped; see below for a v1 run.

The tests run from `PROVIDER_SRC`, so they always test the code in that tree – no
`make provider-build` is needed. Every run really runs: `go test` is called with
`-count=1`, so it never answers from its cache after you changed Keycloak.

## Test against a different Keycloak

Combine the scenario with any image:

```bash
make reset
make up SCENARIOS=provider-acceptance KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.6.4
```

or with a build from source (`make kc`). To mirror a row of the provider's CI matrix
that uses version 1 of fine-grained admin permissions:

```bash
make up SCENARIOS=provider-acceptance KEYCLOAK_FEATURES=preview,admin-fine-grained-authz:v1
```

The default features need Keycloak 26.2 or newer. For the rows of the matrix without
fine-grained admin permissions – Keycloak 26.1 and 26.0, which does not even start with
`admin-fine-grained-authz:v2` – name the features as the provider's CI does:

```bash
make reset
make up SCENARIOS=provider-acceptance KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.0.8 KEYCLOAK_FEATURES=preview
```

## Test the mutual-TLS client

The provider's test `TestAccKeycloakClientConnectHttpsMtlsAuth` connects to Keycloak over
HTTPS with a client certificate. It lives in the package `./keycloak` and is skipped
unless a client certificate and an `https://` URL are given. Add the scenario `tls`,
which lets Keycloak serve HTTPS itself on `MTLS_PORT` (default 9443). The scenarios `tls`
and `mtls` need Keycloak 26.4 or newer, see
[Platform support](../reference/platform-support.md#keycloak-and-provider-versions).

```bash
make up SCENARIOS="tls provider-acceptance"
make provider-testacc TESTPKG=./keycloak KINDCLOAK_URL=https://localhost:9443 \
  TESTARGS="-run TestAccKeycloakClientConnectHttpsMtlsAuth -skip _rejected"
```

With `tls` or `mtls` active, `make provider-testacc` passes the lab CA and client
certificate from `.kindcloak/tls/` to the tests. The provider's own CI uses its test
certificates on port 8443 instead; the test reads both from the environment, so the lab's
certificates work as well.

Keycloak *requests* a client certificate in this scenario but does not require one. The
test shows that HTTPS with a configured client certificate works, not that mutual TLS is
enforced. `-skip _rejected` leaves out `TestAccKeycloakClientConnectHttpsMtlsAuth_rejected`,
which the `-run` expression matches as well: it expects Keycloak to refuse a connection
without a certificate and fails in this scenario.

To check that the client certificate is actually required, take the scenario `mtls`
instead of `tls`: Keycloak then rejects connections without one on port 9443. Without
`-skip`, the run includes `TestAccKeycloakClientConnectHttpsMtlsAuth_rejected`, which
checks that an untrusted and a missing client certificate are refused.

```bash
make up SCENARIOS="mtls provider-acceptance"
make provider-testacc TESTPKG=./keycloak KINDCLOAK_URL=https://localhost:9443 \
  TESTARGS="-run TestAccKeycloakClientConnectHttpsMtlsAuth"
```

## Tune the run

| Variable | Default | Meaning |
|---|---|---|
| `TESTARGS` | – | arguments for `go test` |
| `TESTPKG` | `./provider` | Go package to test, e.g. `./keycloak` for the client tests |
| `TEST_PARALLEL` | `4` | `-parallel` |
| `TEST_TIMEOUT` | `60m` | `-timeout` |
| `KEYCLOAK_CLIENT_TIMEOUT` | `120` | provider client timeout in seconds |

## Known gaps

- The example JARs are compiled against a fixed Keycloak version. On a much newer or
  older Keycloak the two tests that use them may fail for that reason alone.

## Leave the scenario

```bash
make undeploy
make up SCENARIOS=none
```

`make undeploy` empties the database and removes OpenLDAP and Mailpit, which the scenario
installed. An image that you named with `KEYCLOAK_IMAGE` stays the lab's image; go back
to the default one with:

```bash
make kc-release
```

## Related

- [Scenario reference](../reference/scenarios.md#provider-acceptance)
- [Use a locally built provider](use-a-local-provider-build.md)
