# How to write your own scenario

Use this when the setup you need is not covered by the bundled scenarios – another
identity provider to broker with, a reverse proxy with special headers, a second
Keycloak, a network policy.

A scenario is a directory under `scenarios/`. Every file in it is optional; you add only
what you need.

## 1. Create the directory

```bash
mkdir scenarios/my-scenario
```

The directory name is the scenario name: `make up SCENARIOS=my-scenario`.

## 2. Add what the scenario needs

| File | When it is used | Typical content |
|---|---|---|
| `scenario.env` | every command, as defaults below `config/local.env` | settings such as `KIND_WORKERS=2` |
| `values.yaml` | every deploy | Helm values for the Keycloak chart |
| `pre-deploy.sh` | before Keycloak is installed or upgraded | install operators, databases, sidecar services |
| `overlay.sh <dir>` | when the image is resolved | copy files into the image overlay |
| `post-deploy.sh` | after Keycloak is ready | things that need a running Keycloak |
| `info.sh` | `make info` | extra lines for the summary |
| `smoke.sh` | `make smoke` | checks that prove the scenario works |
| `uninstall.sh` | `make undeploy` | remove what `pre-deploy.sh` installed |
| `terraform/` | when you pass `TF_DIR=scenarios/my-scenario/terraform` | example configuration |

Scripts are run with `bash`, in the order the scenarios are listed in `SCENARIOS`;
`uninstall.sh` in the reverse order.

## 3. Start scripts from this skeleton

```bash
#!/usr/bin/env bash
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

k -n "$NAMESPACE" apply -f "$ROOT/scenarios/my-scenario/manifests.yaml" >/dev/null
k -n "$NAMESPACE" rollout status deployment/my-service --timeout=300s >/dev/null
ok "my-service is running"
```

Make the scripts executable; `make lint` checks that:

```bash
chmod +x scenarios/my-scenario/*.sh
```

Sourcing `common.sh` gives a script the whole configuration as variables (`NAMESPACE`,
`RELEASE`, `HTTP_PORT`, `STATE`, …), the kubeconfig of the lab, and helpers:

| Helper | Purpose |
|---|---|
| `k …` | `kubectl` against the lab cluster |
| `info`, `ok`, `warn`, `die` | output; `die` exits with an error |
| `need tool…` | fail with a clear message when a tool is missing |
| `keycloak_pod` | name of a ready Keycloak pod |
| `load_image ref` | copy a locally built image into all cluster nodes |
| `load_credentials` | sets `ADMIN_PASSWORD` and `TF_CLIENT_SECRET` |

Make the scripts idempotent: every deploy runs them again.

What a scenario puts into the Keycloak namespace survives `make reset`, which removes
only Keycloak, the volumes of its database and the Terraform state. Remove it in
`uninstall.sh`. Let that script fail when something cannot be removed – use
`--ignore-not-found` for what may be gone already, not `|| true`: `make undeploy` then
stops and still remembers the scenario for the next attempt.

## 4. Configure Keycloak through `values.yaml`

Use the map-style keys so that several scenarios can be combined without overwriting
each other:

```yaml
env:
  KC_SPI_STICKY_SESSION_ENCODER__INFINISPAN__SHOULD_ATTACH_ROUTE: "false"
proxyHeaders: xforwarded
```

Avoid the list-style keys `extraArgs` and `extraEnv` in scenarios: Helm replaces lists
instead of merging them, so the last scenario would win. All keys are listed in the
[chart values reference](../reference/chart-values.md).

## 5. Publish a port to the host

Host ports are fixed when the cluster is created. The ten published ports and their
NodePorts are listed in [Ports and URLs](../reference/ports-and-urls.md). To reach your
service from the host, give it a `NodePort` Service on one of the NodePorts that your
combination of scenarios does not use, or use `kubectl port-forward`.

## 6. Add files to the Keycloak image

`overlay.sh` receives a staging directory. What you copy there is added to the image:

| Staging directory | Ends up in |
|---|---|
| `providers/` | `/opt/keycloak/providers/` |
| `themes/` | `/opt/keycloak/themes/` |
| `data/` | `/opt/keycloak/data/` |
| `extra/` | `/opt/keycloak/` |

```bash
#!/usr/bin/env bash
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
cp "$ROOT/scenarios/my-scenario/my-provider.jar" "$1/providers/"
```

## 7. Prove that it works

Give the scenario a `smoke.sh` that fails when the scenario is broken, then run:

```bash
make up SCENARIOS=my-scenario
make smoke
make lint
```

Test the real thing in `smoke.sh` – a query, a login, a certificate check. A published
host port accepts TCP connections even when no pod is behind it, so "the port is open"
proves nothing.

## 8. Contribute it

If the scenario is useful to others, open a pull request. Add a section to
[the scenario reference](../reference/scenarios.md) and a recipe to
[Enable and combine scenarios](use-scenarios.md). See
[CONTRIBUTING.md](../../CONTRIBUTING.md).

## Related

- The bundled scenarios in `scenarios/` are working examples; `ldap-mail` is the
  simplest, `tls` shows third-party charts and exported files.
- [Architecture](../explanation/architecture.md#scenarios)
