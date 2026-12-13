# Ports and URLs

## Published ports

The cluster publishes ten ports of its control-plane node on the host. Each host port
leads to a fixed NodePort; whatever Service uses that NodePort is reachable from your
machine. The mapping is created together with the cluster and cannot be changed
afterwards: change a port in `config/local.env`, then `make down && make up` – with
your `SCENARIOS`, which `make down` forgets. All ten
host ports are published, whether or not the scenario that uses one is active, so all of
them must be free when the cluster is created.

| Host port (setting) | NodePort | Served by | Available when |
|---|---|---|---|
| 8080 (`HTTP_PORT`) | 30080 | Keycloak, HTTP | always |
| 9000 (`MGMT_PORT`) | 30900 | Keycloak management interface: `/health/*`, `/metrics` | always |
| 5005 (`KEYCLOAK_DEBUG_PORT`) | 30505 | Keycloak JVM, JDWP | `KEYCLOAK_DEBUG=1` |
| 8443 (`HTTPS_PORT`) | 30443 | Traefik, HTTPS | scenarios `tls`, `mtls` |
| 9443 (`MTLS_PORT`) | 30444 | Keycloak, HTTPS | scenarios `tls`, `mtls` |
| 8025 (`MAILPIT_PORT`) | 30025 | Mailpit web UI | scenarios `ldap-mail`, `provider-acceptance` |
| 3890 (`LDAP_PORT`) | 30389 | OpenLDAP | scenarios `ldap-mail`, `provider-acceptance` |
| 3000 (`GRAFANA_PORT`) | 30300 | Grafana | scenario `observability` |
| 9090 (`PROMETHEUS_PORT`) | 30090 | Prometheus | scenario `observability` |
| 16686 (`JAEGER_PORT`) | 30686 | Jaeger UI | scenario `observability` |

All ports bind to `LISTEN_ADDRESS`, by default `127.0.0.1`. They are not reachable from
other machines. The only other accepted value is `0.0.0.0`; see
[Security](../explanation/security.md) before you use it.

A published port accepts TCP connections even when no Service is behind it; the
connection is then closed without an answer.

## URLs from your machine

| What | URL |
|---|---|
| Keycloak | `http://localhost:8080` |
| Admin console | `http://localhost:8080/admin` |
| OpenID configuration of a realm | `http://localhost:8080/realms/<realm>/.well-known/openid-configuration` |
| Readiness | `http://localhost:9000/health/ready` |
| Metrics | `http://localhost:9000/metrics` |
| Keycloak through the proxy (`tls`, `mtls`) | `https://localhost:8443` |
| Keycloak with client certificates (`tls`, `mtls`) | `https://localhost:9443` |
| Mailpit (`ldap-mail`, `provider-acceptance`) | `http://localhost:8025` |
| Grafana (`observability`) | `http://localhost:3000` |
| Prometheus (`observability`) | `http://localhost:9090` |
| Jaeger (`observability`) | `http://localhost:16686` |

## Addresses inside the cluster

| What | Address |
|---|---|
| Keycloak | `http://keycloak.keycloak.svc:8080` (short: `keycloak:8080` in the same namespace) |
| Keycloak HTTPS (`tls`) | `https://keycloak.keycloak.svc:8443` |
| Keycloak management | `http://keycloak.keycloak.svc:9000` |
| Built-in PostgreSQL | `keycloak-postgres.keycloak.svc:5432`, database, user and password `keycloak` |
| PostgreSQL (`ha`) | `keycloak-db-rw.keycloak.svc:5432`; credentials in Secret `keycloak-db-app` |
| OpenLDAP | `ldap://openldap.keycloak.svc:389` |
| Mailpit SMTP | `mailpit.keycloak.svc:1025` |
| Jaeger OTLP | `http://jaeger.monitoring.svc:4317` (gRPC), `:4318` (HTTP) |
| Prometheus | `http://monitoring-kube-prometheus-prometheus.monitoring.svc:9090` |

Names follow from `NAMESPACE` and `RELEASE`; the table shows the defaults.

## Which URL Keycloak puts into tokens

Without a configured host name Keycloak derives its public URL from each request. The
issuer of a token is therefore the address the token was requested on:

| Requested through | Issuer |
|---|---|
| `http://localhost:8080` | `http://localhost:8080/realms/<realm>` |
| `https://localhost:8443` (`tls`) | `https://localhost:8443/realms/<realm>` |
| `http://keycloak.keycloak.svc:8080` (from a pod) | `http://keycloak.keycloak.svc:8080/realms/<realm>` |

To get one issuer for all of them, see
[Use a custom host name](../how-to/use-a-custom-hostname.md).

## Kubernetes API

The kubeconfig of the lab is `.kindcloak/kubeconfig`; its context is
`kind-<CLUSTER_NAME>`, by default `kind-kindcloak`. Your `~/.kube/config` does not know
the lab, so pass the file to every Kubernetes tool – for a whole shell session:

```bash
export KUBECONFIG="$PWD/.kindcloak/kubeconfig"
kubectl -n keycloak get pods
```

or per command:

```bash
kubectl --kubeconfig .kindcloak/kubeconfig -n keycloak get pods
k9s --kubeconfig .kindcloak/kubeconfig -n keycloak
```

[k9s](https://k9scli.io/) is an optional terminal UI for Kubernetes that shows pods,
logs and events live; kindcloak does not need it.

The cluster has no metrics-server: `kubectl top` fails and k9s shows CPU and memory as
`n/a`. Keycloak's own metrics are on `http://localhost:9000/metrics`, and the scenario
`observability` adds Prometheus and Grafana.

## Related

- [Configuration](configuration.md)
- [Use a custom host name](../how-to/use-a-custom-hostname.md)
- [Run a second lab next to the first](../how-to/run-a-second-lab.md)
