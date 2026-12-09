# Configuration

## Where settings come from

A setting is taken from the first place that defines it:

1. the environment or the `make` command line – `make up HTTP_PORT=9080`
2. `config/local.env` – your personal settings, ignored by Git
3. `scenarios/<name>/scenario.env` of every active scenario, in the order listed
4. `config/defaults.env`

The files contain plain `KEY=VALUE` lines. Comments start with `#` on their own line.
Values are not expanded by a shell; quotes around a value are removed.

Two values are remembered between commands in `.kindcloak/`:

- the active scenarios (`SCENARIOS`), until you name a different set or run `make down`
  or `make undeploy`. A `SCENARIOS` line in `config/local.env` counts as naming a set:
  it wins over the remembered one on every command;
- the image – built from source, or named with `KEYCLOAK_IMAGE` in the environment or on
  the command line – until `make kc-release` or another explicit `KEYCLOAK_IMAGE`. A
  remembered image wins over `KEYCLOAK_IMAGE` from `config/local.env`.

`KINDCLOAK_STATE` is read from the environment only; in `config/local.env` it is an
error. It moves the state directory, by default `.kindcloak/` in the checkout; a relative
path counts from the checkout, `~/` is your home directory. The directory must be new,
empty or a state directory
that kindcloak created (it holds the file `.kindcloak-state`) – any other directory is
refused, because `make down` and `make clean` delete in it. See
[Run a second lab next to the first](../how-to/run-a-second-lab.md).

`NO_COLOR`, set to any value in the environment, turns off coloured output.

Helm values that have no setting can be put into `config/values.local.yaml`; the file is
passed to every deploy after the scenario values. See [Chart values](chart-values.md).

> [!NOTE]
> No setting starts with `KC_`. Keycloak reads every `KC_*` environment variable as its
> own configuration, including during the Maven build.

## Cluster

| Setting | Default | Meaning |
|---|---|---|
| `CLUSTER_NAME` | `kindcloak` | Name of the kind cluster. A lab only works with a cluster that was created from its own state directory; a cluster of this name from another checkout is refused. |
| `KIND_NODE_IMAGE` | *(empty)* | Node image, e.g. `kindest/node:v1.34.0@sha256:…`. Empty uses the image your kind version ships with. |
| `KIND_WORKERS` | `0` | Number of worker nodes, a whole number. Applied when the cluster is created. |
| `LISTEN_ADDRESS` | `127.0.0.1` | Address the host ports bind to: `127.0.0.1` or `0.0.0.0`. Other addresses are refused, because the lab is reached through `localhost`. |
| `CONTAINER_ENGINE` | `docker` | Command used to build, inspect and save images. |
| `SCENARIOS` | *(remembered)* | Space separated scenario names; `none` for no scenario. |

## Host ports

Applied when the cluster is created. See [Ports and URLs](ports-and-urls.md).

| Setting | Default | Reaches |
|---|---|---|
| `HTTP_PORT` | `8080` | Keycloak HTTP |
| `HTTPS_PORT` | `8443` | HTTPS through the ingress controller (`tls`) |
| `MTLS_PORT` | `9443` | Keycloak HTTPS with client certificates (`tls`, `mtls`) |
| `MGMT_PORT` | `9000` | Keycloak health and metrics |
| `KEYCLOAK_DEBUG_PORT` | `5005` | JDWP, when `KEYCLOAK_DEBUG=1` |
| `MAILPIT_PORT` | `8025` | Mailpit web UI (`ldap-mail`) |
| `LDAP_PORT` | `3890` | OpenLDAP (`ldap-mail`) |
| `GRAFANA_PORT` | `3000` | Grafana (`observability`) |
| `PROMETHEUS_PORT` | `9090` | Prometheus (`observability`) |
| `JAEGER_PORT` | `16686` | Jaeger UI (`observability`) |

## Keycloak

| Setting | Default | Meaning |
|---|---|---|
| `NAMESPACE` | `keycloak` | Namespace of Keycloak, its database and the Terraform state. |
| `RELEASE` | `keycloak` | Helm release name; also the name of the Deployment and Service. At most 40 characters. |
| `KEYCLOAK_IMAGE` | `quay.io/keycloak/keycloak:26.8.2` | Image to run while the lab remembers no other one. Given in the environment or on the command line, it replaces the remembered image and is remembered itself. |
| `KEYCLOAK_COMMAND` | *(empty)* | `start` or `start-dev`. Empty leaves it to the chart and scenarios (`start`). |
| `KEYCLOAK_FEATURES` | *(empty)* | Comma separated feature list, e.g. `preview,admin-fine-grained-authz:v2`. |
| `KEYCLOAK_REPLICAS` | *(empty)* | Number of Keycloak pods. Empty leaves it to the chart and scenarios (1). |
| `KEYCLOAK_LOG_LEVEL` | *(empty)* | e.g. `debug` or `info,org.keycloak.events:debug`. |
| `KEYCLOAK_EXTRA_ARGS` | *(empty)* | Extra `kc.sh` arguments, space separated. Each one reaches Keycloak as it is, commas and backslashes included. |
| `KEYCLOAK_DEBUG` | `0` | `1` opens the JDWP port. |
| `KEYCLOAK_DEBUG_SUSPEND` | `0` | `1` makes the JVM wait for a debugger at start. Only with `KEYCLOAK_DEBUG=1`. |
| `ADMIN_USERNAME` | `admin` | Bootstrap admin user. Only applied on an empty database. |
| `ADMIN_PASSWORD` | *(generated)* | Bootstrap admin password. Empty generates one and stores it in `.kindcloak/credentials.env`. A password of your own is not stored: set it in `config/local.env`, so that every command gets it. |
| `ROLLOUT_TIMEOUT` | `600` | Seconds to wait for Keycloak to become ready, a whole number. Not applied while the JVM waits for a debugger (`KEYCLOAK_DEBUG=1 KEYCLOAK_DEBUG_SUSPEND=1`). |

## Keycloak from source

| Setting | Default | Meaning |
|---|---|---|
| `KEYCLOAK_SRC` | `../keycloak` | Keycloak source tree. Relative paths are relative to the kindcloak checkout. |
| `KEYCLOAK_REPO_URL` | `https://github.com/keycloak/keycloak.git` | Repository `make kc-pr` fetches pull requests from. |
| `MVN_ARGS` | *(empty)* | Extra arguments for the Maven build. |
| `MAVEN_REPO` | `.kindcloak/maven` | Maven repository the Keycloak builds install into; `MAVEN_REPO_FALLBACK` is still read. The default is `maven/` in the state directory of the lab. Empty = Maven's default (`~/.m2/repository`). Other relative paths are relative to the kindcloak checkout. |
| `MAVEN_REPO_FALLBACK` | `~/.m2/repository` | Maven repository the builds take from what `MAVEN_REPO` does not hold; nothing is written there. Empty = none. Not used when `MAVEN_REPO` is empty. |
| `MAVEN_SETTINGS` | *(empty)* | Maven settings file for the Keycloak builds. Empty = Maven's own, `~/.m2/settings.xml`. `config/maven-central-only.xml` is a file without mirrors, profiles and credentials. Relative paths are relative to the kindcloak checkout. |
| `MODULES` | – | Module directories for `make kc-patch`. |
| `PR` | – | Pull request number for `make kc-pr` and `make provider-pr`. |

## Terraform and the provider

| Setting | Default | Meaning |
|---|---|---|
| `TF_BIN` | `terraform` | `terraform` or `tofu`. |
| `TF_DIR` | `terraform/base` | Directory of the configuration to run; relative to the checkout, `~/` is your home directory. Each directory has its own state, the Secret `tfstate-default-<name>-<checksum of the path>`, however the path is written. |
| `TF_PARALLELISM` | *(empty)* | Value for `-parallelism`. Empty uses Terraform's default. |
| `PROVIDER` | `release` | `release` uses the registry, `local` the build in `.kindcloak/provider/`. |
| `PROVIDER_VERSION` | *(empty)* | Exact released version, e.g. `5.9.0`. Empty uses the constraint in the `.tf` files. |
| `PROVIDER_SRC` | `../terraform-provider-keycloak` | Provider source tree. |
| `PROVIDER_REPO_URL` | `https://github.com/keycloak/terraform-provider-keycloak.git` | Repository `make provider-pr` fetches pull requests from. |
| `PROVIDER_BUILD` | `host` | `host` runs `go build` on your machine, `docker` in a container. |
| `KINDCLOAK_URL` | `http://localhost:<HTTP_PORT>` | URL Terraform and the acceptance tests use to reach Keycloak. |
| `TF_CLIENT_ID` | `terraform` | Client Terraform authenticates with. |
| `TF_CLIENT_SECRET` | *(generated)* | Its secret. Empty generates one and stores it in `.kindcloak/credentials.env`. A secret of your own is not stored: set it in `config/local.env`. |
| `BOOTSTRAP` | `kindcloak` | Who creates that client after a deploy: `kindcloak` (built in), `upstream` (a scenario does it), `none`. |

The Terraform targets export these variables for the provider: `KEYCLOAK_URL`,
`KEYCLOAK_REALM` (`master`), `KEYCLOAK_CLIENT_ID`, `KEYCLOAK_CLIENT_SECRET`, and for
`https://` URLs `TF_VAR_root_ca_certificate_file` when `.kindcloak/tls/ca.crt` exists.

## Pinned third-party versions

Renovate keeps these current, together with the defaults in this page (see
`renovate.json`).

| Setting | Default | Helm chart | Used by |
|---|---|---|---|
| `CERT_MANAGER_VERSION` | `v1.21.3` | `quay.io/jetstack/charts/cert-manager` | `tls`, `mtls` |
| `TRAEFIK_CHART_VERSION` | `42.4.3` | `ghcr.io/traefik/helm/traefik` | `tls`, `mtls` |
| `CNPG_CHART_VERSION` | `0.29.2` | `ghcr.io/cloudnative-pg/charts/cloudnative-pg` | `ha` |
| `KUBE_PROMETHEUS_STACK_VERSION` | `93.11.1` | `ghcr.io/prometheus-community/charts/kube-prometheus-stack` | `observability` |

| Setting | Default | Used by |
|---|---|---|
| `POSTGRES_IMAGE` | `postgres:17-alpine` | built-in database |
| `OPENLDAP_IMAGE` | `bitnamilegacy/openldap:2.6` | `ldap-mail`, `provider-acceptance` |
| `MAILPIT_IMAGE` | `axllent/mailpit:v1.34.1` | `ldap-mail`, `provider-acceptance` |
| `JAEGER_IMAGE` | `jaegertracing/jaeger:2.23.0` | `observability` |
| `KEYCLOAK_DASHBOARDS_REF` | `f819507c13206e9b0d2ca0b95470bac605361a43` | `observability`: commit of [keycloak/keycloak-grafana-dashboard](https://github.com/keycloak/keycloak-grafana-dashboard) the Grafana dashboards are downloaded from |

Used only by `make lint`, when the tool itself is not installed:

| Setting | Default | Image |
|---|---|---|
| `SHELLCHECK_VERSION` | `v0.11.0` | `koalaman/shellcheck` |
| `ACTIONLINT_VERSION` | `1.7.12` | `rhysd/actionlint` |

## Files in `.kindcloak/`

| Path | Content |
|---|---|
| `.kindcloak-state` | Empty marker of a state directory that kindcloak created; see `KINDCLOAK_STATE` above. |
| `kubeconfig` | Kubeconfig of the lab cluster. Your `~/.kube/config` is never touched. |
| `kind-config.yaml` | The kind configuration the cluster was created with. |
| `cluster-id` | ID of the cluster's control-plane container: what tells the lab's cluster from another one of the same name. |
| `credentials.env` | Generated admin password and client secret. |
| `scenarios` | Active scenarios. |
| `image` | Image the next deploy uses, when it differs from `KEYCLOAK_IMAGE`. |
| `image-src` | Source tree the image was built from; `make kc-patch` checks it. |
| `kind-load.log` | Output of the last image load into the cluster nodes. |
| `maven/` | Maven repository of the Keycloak builds (`MAVEN_REPO`). |
| `build/` | Build contexts for images. |
| `provider/`, `dev.tfrc` | Local provider build and the Terraform CLI configuration that selects it. |
| `src/` | kindcloak's own clones for pull requests. |
| `tf/` | Terraform working data (`TF_DATA_DIR`), one directory per configuration. |
| `tf-overrides` | Where a `kindcloak_override.tf` was written (`PROVIDER_VERSION`), so that `make clean` finds it outside the checkout. |
| `tls/` | CA and client certificate exported by the `tls` scenario. |
| `gocache/` | Go cache of `PROVIDER_BUILD=docker`. |
| `broken-links.txt`, `image-tags.txt`, `stale-tags.txt` | Reports of the last `make lint`. |
