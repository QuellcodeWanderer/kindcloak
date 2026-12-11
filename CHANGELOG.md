# Changelog

## [Unreleased]

### Added

- `MAVEN_SETTINGS` and `MAVEN_REPO_FALLBACK`: a Keycloak build can run without the
  Maven settings and the repository in `~/.m2`, so that `999.0.0-SNAPSHOT` artifacts
  from a company repository or a fork never reach it. `config/maven-central-only.xml`
  is a settings file for that.

### Changed

- The Maven that Keycloak's build starts by itself to check the dependencies of the
  distribution uses the repository of the lab (`MAVEN_REPO`) as well. It used to read
  and write `~/.m2/repository`.
- The user of the demo realm has a user name that differs from the email address
  (`ponder`, `stibbons@example.test`), so that login by user name and login by email
  address can be told apart. With it the test data got new names, after characters from
  the Discworld. In `terraform/base` the user `alice` is now `ponder`, the group `staff`
  is `faculty` and the client `demo-app` is `hex`, with the outputs `hex_client_id` and
  `hex_client_secret`. In the scenario `ldap-mail` the LDAP users `carol` and `dave` are
  `gytha` and `magrat` in the group `coven`, and the local user `erin` is `esme`.

## [0.1.0] - 2026-12-09

First public release.

### Added

- kind cluster with fixed host ports and its own kubeconfig (`make up`, `make down`,
  `make doctor`). A lab works only with the cluster it created: a cluster of the same
  name from another checkout is refused, never reset or deleted.
- Helm chart for Keycloak with a built-in PostgreSQL, CloudNativePG or an external
  database. The values `env` and `extraEnv` add environment variables and replace the
  chart's own of the same name.
- `make deploy` waits for the rollout and stops early, with the next step to take, when
  Keycloak keeps crashing or cannot get its image.
- Lab lifecycle: `make reset`, `make undeploy`, `make clean`; checks with `make smoke`
  and `make diagnose`.
- Keycloak from source: `make kc`, `make kc-patch`, `make kc-pr`, `make kc-release`.
  The nightly image of `main` runs without a build: it is pulled again whenever
  Keycloak starts, and a deploy rolls it out again at most once a day.
  Builds install into kindcloak's own Maven repository (`MAVEN_REPO`, default
  `.kindcloak/maven`) instead of `~/.m2`.
- Image overlays for custom provider JARs, themes and data files.
- Nothing leaves the machine: Grafana, Traefik and Mailpit run with their usage reports
  and version checks switched off.
- Remote debugging of Keycloak with `KEYCLOAK_DEBUG=1`, including start-up with
  `KEYCLOAK_DEBUG_SUSPEND=1`: the deploy then waits for the debugger without a timeout.
- Terraform against the lab with the released provider, a pinned release or a local
  build (`PROVIDER=local`); state stored in the cluster. `make tf-env` prints the
  environment for running `terraform` by hand, including `TF_DATA_DIR`.
- Provider from source: `make provider-build`, `make provider-pr`,
  `make provider-testacc`.
- Scenarios: `ha`, `ldap-mail`, `tls`, `mtls`, `observability`, `provider-acceptance`,
  each with a smoke test. The Grafana dashboards of `observability` come from a pinned
  commit (`KEYCLOAK_DASHBOARDS_REF`).
- A second lab next to the first: `KINDCLOAK_STATE` moves the state directory. Only a
  directory that is new, empty or was created by kindcloak is accepted, so that
  `make down` and `make clean` never delete in another one.
- Path settings (`TF_DIR`, `KEYCLOAK_SRC`, `PROVIDER_SRC`, `MAVEN_REPO`) accept a leading
  `~/`.
- `make lint` with the static checks that CI runs; `STRICT=1` turns a check that could
  not run into a failure.
- Documentation structured after Diátaxis for Linux, macOS and Windows (WSL2).

[Unreleased]: https://github.com/QuellcodeWanderer/kindcloak/compare/0.1.0...HEAD
[0.1.0]: https://github.com/QuellcodeWanderer/kindcloak/releases/tag/0.1.0
