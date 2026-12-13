# Scenarios

A scenario is a directory in `scenarios/`. This page lists what each bundled scenario
installs, sets and exposes. For usage see
[Enable and combine scenarios](../how-to/use-scenarios.md); for the file layout see
[Write your own scenario](../how-to/write-a-scenario.md).

| Scenario | Purpose | Extra memory (rough) | Needs |
|---|---|---|---|
| [`ha`](#ha) | clustered Keycloak on a replicated database | 3 GB | new cluster |
| [`ldap-mail`](#ldap-mail) | user federation and outgoing mail | 0.2 GB | – |
| [`tls`](#tls) | reverse proxy with TLS, mutual TLS | 0.3 GB | – |
| [`mtls`](#mtls) | like `tls`, client certificate required | 0.3 GB | – |
| [`observability`](#observability) | metrics, dashboards, traces | 1 GB | – |
| [`provider-acceptance`](#provider-acceptance) | environment for the provider's acceptance tests | 0.2 GB | empty database |

Scenarios can be combined freely, with four restrictions: `ha` should not be combined
with `KEYCLOAK_DEBUG=1`; `ha` refuses `provider-acceptance` and
`KEYCLOAK_COMMAND=start-dev`, because replicas in dev mode do not form a cluster; `tls`
and `mtls` exclude each other; and `provider-acceptance` already includes `ldap-mail`.

## `ha`

Three Keycloak replicas spread over three worker nodes, on a three-instance PostgreSQL
cluster managed by [CloudNativePG](https://cloudnative-pg.io/).

| | |
|---|---|
| Settings | `KIND_WORKERS=3` |
| Installs | CloudNativePG operator (Helm chart `cloudnative-pg`, namespace `cnpg-system`) |
| Chart values | `replicas: 3`, `database.mode: cnpg`, `database.cnpg.instances: 3` |
| Creates | `Cluster` `keycloak-db` with the Services `keycloak-db-rw`, `-ro`, `-r` |
| After deploy | waits until all three PostgreSQL instances are ready |
| Smoke test | three ready replicas, three ready database instances, a cluster view of three |

Keycloak nodes discover each other through the shared database (`jdbc-ping`); there is
no headless Service. Pods prefer different nodes (`podAntiAffinity`, preferred).

## `ldap-mail`

| | |
|---|---|
| Installs | Deployment and Service `openldap`, Deployment `mailpit` with the Services `mailpit` and `mailpit-ui`, in the Keycloak namespace |
| Host ports | Mailpit UI on `MAILPIT_PORT`, LDAP on `LDAP_PORT` |
| Example | `scenarios/ldap-mail/terraform`: realm `ldap-mail` with SMTP settings, LDAP federation, a group mapper and the local user `esme` (password `esme`, address `esme@example.test`) |
| Smoke test | Mailpit API answers; the directory returns the seeded user |

OpenLDAP:

| | |
|---|---|
| URL inside the cluster | `ldap://openldap:389` |
| Base DN | `dc=example,dc=org` |
| Bind DN / password | `cn=admin,dc=example,dc=org` / `admin` |
| Users | `uid=gytha` and `uid=magrat` in `ou=users`, password equal to the user name, object class `inetOrgPerson`, no email address |
| Group | `cn=coven` in `ou=groups`, object class `groupOfNames` |
| Image | `OPENLDAP_IMAGE`. The default comes from an archive repository that is no longer updated; a replacement must understand the same `LDAP_*` environment variables and listen on port 1389. |

Mailpit accepts any mail on `mailpit:1025` without authentication and shows it in its
web UI. Nothing is delivered.

## `tls`

| | |
|---|---|
| Installs | cert-manager (namespace `cert-manager`), Traefik (namespace `traefik`) |
| Creates | ClusterIssuers `kindcloak-selfsigned` and `kindcloak-ca`; Certificates `keycloak-tls` (server) and `keycloak-client` (client); a Traefik TLSStore `default` that makes `keycloak-tls` Traefik's default certificate |
| Chart values | `proxyHeaders: xforwarded`, `ingress.enabled: true`, `https.enabled: true`, `https.clientAuth: request` |
| Host ports | `HTTPS_PORT` → Traefik, `MTLS_PORT` → Keycloak |
| Exports | `.kindcloak/tls/ca.crt`, `client.crt`, `client.key` |
| Smoke test | issuer behind the proxy is `https://localhost:<HTTPS_PORT>/…`; direct TLS works with and without the client certificate |

Two TLS paths exist side by side:

| URL | TLS ends at | Keycloak sees |
|---|---|---|
| `https://localhost:8443` | Traefik | plain HTTP with `X-Forwarded-*` headers |
| `https://localhost:9443` | Keycloak | the TLS connection, including an optional client certificate verified against the lab CA |

The server certificate is valid for `localhost`, `127.0.0.1` and the Service names of
Keycloak, on both ports. Plain HTTP on `HTTP_PORT` stays available.

Requires Keycloak 26.4 or newer; so does `mtls`. See
[Platform support](platform-support.md#keycloak-and-provider-versions).

## `mtls`

The `tls` scenario with one difference: Keycloak *requires* a client certificate on its
direct TLS port. Use it to check that a client really presents one, and that requests
without one are rejected.

| | |
|---|---|
| Installs, creates, exports | as `tls` – its hooks are reused |
| Chart values | as `tls`, but `https.clientAuth: required` |
| Host ports | `HTTPS_PORT` → Traefik, `MTLS_PORT` → Keycloak |
| Smoke test | issuer behind the proxy is `https://localhost:<HTTPS_PORT>/…`; direct TLS accepts the lab client certificate and rejects requests without one or with a certificate of another CA |

| URL | TLS ends at | Client certificate |
|---|---|---|
| `https://localhost:8443` | Traefik | not asked for |
| `https://localhost:9443` | Keycloak | required, verified against the lab CA |

Plain HTTP on `HTTP_PORT` stays available, so `make tf-apply` and the admin console work
as usual.

## `observability`

| | |
|---|---|
| Installs | Helm chart `kube-prometheus-stack` as release `monitoring` (namespace `monitoring`), reduced to the operator, one Prometheus and Grafana; a Jaeger Deployment |
| Chart values | `metrics.serviceMonitor.enabled: true`, `tracing.enabled: true`, histogram and user event metrics switched on |
| Host ports | Grafana on `GRAFANA_PORT`, Prometheus on `PROMETHEUS_PORT`, Jaeger on `JAEGER_PORT` |
| Smoke test | Grafana healthy and the Keycloak dashboards loaded with their data source filled in; Prometheus reports Keycloak as `up`; Jaeger API answers and has traces from Keycloak |

Grafana: user `admin`, password `admin`; anonymous users can view. The folder
*Keycloak* contains the dashboards from
[keycloak/keycloak-grafana-dashboard](https://github.com/keycloak/keycloak-grafana-dashboard),
downloaded when Grafana starts, at the commit `KEYCLOAK_DASHBOARDS_REF`. Prometheus selects every `ServiceMonitor` and
`PodMonitor` in the cluster. Jaeger keeps traces in memory; Keycloak samples every
request.

## `provider-acceptance`

Reproduces the environment that terraform-provider-keycloak uses for its acceptance
tests. See [Run the provider's acceptance tests](../how-to/run-provider-acceptance-tests.md).

| | |
|---|---|
| Settings | `ADMIN_USERNAME=keycloak`, `ADMIN_PASSWORD=password`, `TF_CLIENT_ID=terraform`, `TF_CLIENT_SECRET=884e0f95-…` (the values hard-coded in the provider repository), `BOOTSTRAP=upstream` |
| Chart values | `command: start-dev`, `features: preview,admin-fine-grained-authz:v2` |
| Installs | OpenLDAP and Mailpit as in `ldap-mail` |
| Image overlay | from `PROVIDER_SRC`: the example user federation JAR and the example authorization policy JAR in `providers/`, `provider/testdata` in `/opt/keycloak/testdata`, the test keystore in `/opt/keycloak/data/tf-acc-keystore` |
| After deploy | runs the provider's `scripts/create-terraform-client.sh` (clients `terraform` and `terraform-jwt`, long token lifespans in the master realm) |
| Smoke test | as `ldap-mail`; the running Keycloak holds both example JARs, the test data and the test keystore |

Requires `PROVIDER_SRC`, `curl` and `jq`; `zip` and a JDK for the first start, which
builds the two example JARs in `PROVIDER_SRC`; Go for the tests themselves; Keycloak 26.2
or newer for the default features; and an empty database when it is switched on or off.

## Related

- [Enable and combine scenarios](../how-to/use-scenarios.md)
- [Write your own scenario](../how-to/write-a-scenario.md)
