# Chart values

Values of the Helm chart in `charts/keycloak`. The chart is made for this lab: it is
small, has no production safeguards and may change between kindcloak versions.

Values are layered in this order, later ones winning:

1. `charts/keycloak/values.yaml`
2. `scenarios/<name>/values.yaml` of every active scenario, in the order listed
3. `config/values.local.yaml`, if it exists
4. values the scripts set from [settings](configuration.md) – marked *(script)* below

## Image and process

| Key | Default | Meaning |
|---|---|---|
| `image.ref` | `""` | Full image reference. Empty = `quay.io/keycloak/keycloak:` with the chart's `appVersion`. *(script)* |
| `image.pullPolicy` | `IfNotPresent` | `Never` for images built by kindcloak, `Always` for the tags `nightly` and `latest`. *(script)* |
| `image.id` | `""` | Content id of a local image, or the date for the tags `nightly` and `latest`; a change forces a rollout. *(script)* |
| `replicas` | `1` | Number of pods. *(script, from `KEYCLOAK_REPLICAS`)* |
| `command` | `start` | `start` or `start-dev`. *(script, from `KEYCLOAK_COMMAND`)* |
| `extraArgs` | `[]` | Extra `kc.sh` arguments. A list: the last values file wins. |
| `userArgs` | `[]` | Like `extraArgs`; reserved for `KEYCLOAK_EXTRA_ARGS`. *(script)* |
| `env` | `{}` | Extra environment variables as a map, `NAME: "value"`. Maps from several values files are merged. A name the chart sets itself (`KC_LOG_LEVEL`, for example) is replaced. |
| `extraEnv` | `[]` | Extra environment variables in Kubernetes syntax (`valueFrom` …). A list. An entry replaces a variable of the same name from `env` and from the chart. |
| `extraVolumes`, `extraVolumeMounts` | `[]` | Passed through to the pod. |
| `resources` | 250m CPU, 768Mi requested; 2Gi limit | Container resources. |
| `antiAffinity` | `true` | Prefer different nodes when `replicas` > 1. |

## Keycloak options

| Key | Default | Meaning |
|---|---|---|
| `admin.username`, `admin.password` | `admin` / `admin` | Bootstrap admin. *(script, from `ADMIN_USERNAME`, `ADMIN_PASSWORD`)* |
| `hostname` | `""` | Public URL (`KC_HOSTNAME`), with dynamic backchannel. Empty sets `hostname-strict=false`. |
| `proxyHeaders` | `""` | `xforwarded` or `forwarded` (`KC_PROXY_HEADERS`). |
| `features` | `""` | `KC_FEATURES`. *(script, from `KEYCLOAK_FEATURES`)* |
| `featuresDisabled` | `""` | `KC_FEATURES_DISABLED`. |
| `logLevel` | `info` | `KC_LOG_LEVEL`. *(script, from `KEYCLOAK_LOG_LEVEL`)* |
| `debug.enabled` | `false` | Open JDWP on port 5005 and relax the liveness probe. *(script, from `KEYCLOAK_DEBUG`)* |
| `debug.suspend` | `false` | Wait for a debugger at start. *(script, from `KEYCLOAK_DEBUG_SUSPEND`)* |
| `tracing.enabled` | `false` | `KC_TRACING_ENABLED`. |
| `tracing.endpoint` | `""` | OTLP endpoint, required when tracing is enabled. |

Always set by the chart: `KC_DB=postgres`, `KC_HTTP_ENABLED=true`,
`KC_HEALTH_ENABLED=true`, `KC_METRICS_ENABLED=true`, `KC_HTTP_MANAGEMENT_SCHEME=http`
and `-Djgroups.bind.address` with the pod IP.

## TLS

| Key | Default | Meaning |
|---|---|---|
| `https.enabled` | `false` | Keycloak serves HTTPS on port 8443 in addition to HTTP. |
| `https.secretName` | `""` | `kubernetes.io/tls` Secret with certificate and key. Required when enabled. |
| `https.clientAuth` | `""` | `none`, `request` or `required` (`KC_HTTPS_CLIENT_AUTH`). |
| `https.truststoreSecretName` | `""` | Secret whose `ca.crt` is the only CA trusted for client certificates. |

## Network

| Key | Default | Meaning |
|---|---|---|
| `service.type` | `NodePort` | Service type. |
| `service.nodePorts.http` | `30080` | See [Ports and URLs](ports-and-urls.md). |
| `service.nodePorts.management` | `30900` | |
| `service.nodePorts.https` | `30444` | Used when `https.enabled`. |
| `service.nodePorts.debug` | `30505` | Used when `debug.enabled`, by a separate Service `<release>-debug` that also reaches a pod that is not ready yet (`debug.suspend`). |
| `ingress.enabled` | `false` | Create an Ingress for the HTTP port. |
| `ingress.className` | `traefik` | Ingress class. |
| `ingress.host` | `""` | Host rule; empty matches every host. |
| `ingress.tlsSecretName` | `""` | TLS Secret for the Ingress. |
| `ingress.annotations` | `{}` | Annotations of the Ingress. |
| `metrics.serviceMonitor.enabled` | `false` | Create a `ServiceMonitor` for `/metrics` (needs the Prometheus operator). |
| `metrics.serviceMonitor.interval` | `15s` | Scrape interval. |
| `metrics.serviceMonitor.labels` | `{}` | Extra labels of the `ServiceMonitor`. |

## Database

| Key | Default | Meaning |
|---|---|---|
| `database.mode` | `builtin` | `builtin`: one PostgreSQL pod from this chart. `cnpg`: a CloudNativePG `Cluster`. `external`: a database you provide. |
| `database.name` | `keycloak` | Database name. |
| `database.username`, `database.password` | `keycloak` / `keycloak` | Credentials for `builtin` and `external`. With `cnpg` the user is `database.username`; the operator generates the password. |
| `database.builtin.image` | `postgres:19-alpine` | *(script, from `POSTGRES_IMAGE`)* |
| `database.builtin.storage` | `1Gi` | Size of the volume. |
| `database.cnpg.instances` | `3` | PostgreSQL instances. |
| `database.cnpg.storage` | `1Gi` | Volume size per instance. |
| `database.external.host` | `""` | Required for `external`. |
| `database.external.port` | `5432` | |

## What the chart creates

| Kind | Name | When |
|---|---|---|
| Deployment, Service | `<release>` | always |
| Secret | `<release>-credentials` | always |
| StatefulSet, Service | `<release>-postgres` | `database.mode: builtin` |
| `Cluster` (postgresql.cnpg.io) | `<release>-db` | `database.mode: cnpg` |
| Service | `<release>-debug` | `debug.enabled` (also reaches a pod that is not ready yet) |
| Ingress | `<release>` | `ingress.enabled` |
| ServiceMonitor | `<release>` | `metrics.serviceMonitor.enabled` |

Each Keycloak pod has an init container that waits for the database port, a startup
probe on `/health/started` (up to ten minutes), and readiness and liveness probes on the
management port.

## Example: `config/values.local.yaml`

```yaml
logLevel: "info,org.keycloak.events:debug"
env:
  KC_SPI_EVENTS_LISTENER__JBOSS_LOGGING__SUCCESS_LEVEL: info
resources:
  limits:
    memory: 3Gi
```

## Related

- [Configuration](configuration.md)
- [Run Keycloak on an external database](../how-to/use-an-external-database.md)
- [Write your own scenario](../how-to/write-a-scenario.md)
