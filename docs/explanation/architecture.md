# Architecture

This page describes what the lab consists of and how the pieces relate. It explains the
default setup first and then how scenarios extend it.

## The picture

```text
 your machine                                   │  kind cluster "kindcloak" (containers)
                                                │
  browser ───────────── http://localhost:8080 ──┼─▶ NodePort 30080 ─▶ Service keycloak
  curl / Prometheus ─── http://localhost:9000 ──┼─▶ NodePort 30900 ─▶   │
  IDE debugger ──────── localhost:5005 ─────────┼─▶ NodePort 30505 ─▶   ▼
                                                │                  Deployment keycloak
  terraform ─┬─ provider (release or your build)│                       │
             │        └── Admin REST API ───────┼─▶ (same port 8080)    ▼
             └─ state ── Kubernetes API ────────┼─▶ Secret tfstate-…   StatefulSet
                                                │                  keycloak-postgres
  ../keycloak ── mvn ── docker build ── load ───┼─▶ image on every node
  ../terraform-provider-keycloak ── go build    │
        └─▶ .kindcloak/provider/                │
```

Three things run on your machine: your browser, Terraform, and the builds. Everything
else runs in the cluster.

## The cluster

[kind](https://kind.sigs.k8s.io/) runs every Kubernetes node as a container. The lab
uses one control-plane node by default; the `ha` scenario adds three workers. Because
nodes are containers, the cluster is created in seconds, costs nothing when deleted, and
behaves the same on Linux, macOS and Windows – the container engine hides the
differences.

A kind cluster has no load balancer and no route from your machine to pod IPs. The lab
therefore publishes a fixed set of **host ports**, each wired to a **NodePort** of the
control-plane node when the cluster is created (see
[Ports and URLs](../reference/ports-and-urls.md)). A Service that uses one of these
NodePorts becomes reachable on `localhost`. This is why the default URL is simply
`http://localhost:8080`, why no hosts-file entry is needed, and also why ports cannot be
changed without re-creating the cluster.

The cluster has its own kubeconfig in `.kindcloak/`. Your `~/.kube/config` and its
current context are never modified, so a stray `kubectl` in another terminal cannot hit
the lab by accident – and the lab's scripts cannot hit another cluster.

## Keycloak in the cluster

Keycloak is installed by a small Helm chart that lives in this repository
(`charts/keycloak`). It creates a Deployment, a Service, a Secret with the bootstrap
credentials and, by default, a single PostgreSQL pod with a persistent volume.

Some properties matter for testing:

- **Production mode, not `start-dev`.** Keycloak runs with `start` against PostgreSQL,
  with health and metrics on the management port. Behavior that differs between dev
  and production mode shows up here as it would for users.
- **Not pre-optimized.** The image is started without `--optimized`. Keycloak therefore
  runs its build step ("augmentation") inside the pod at every start, with the
  configuration and the JARs it finds. That costs some seconds per start and buys
  flexibility: changing a build-time option, adding a provider JAR or swapping a
  module JAR needs no image rebuild beyond copying the file in.
- **No fixed host name.** With `hostname-strict=false` Keycloak accepts any address and
  derives URLs from the request. Convenient for a lab, wrong for production, and
  occasionally not what a test needs –
  [Use a custom host name](../how-to/use-a-custom-hostname.md) covers that case.
- **Persistent database.** Restarting or upgrading the Keycloak pod keeps the data.
  `make reset` is the explicit way to drop it.

## Terraform and the provider

Terraform runs on your machine, as it would in a pipeline, and talks to Keycloak's
Admin REST API on `localhost:8080`.

After each deploy, kindcloak creates a confidential client named `terraform` in the
master realm, enables its service account and grants it the `admin` role. Terraform
authenticates with the client-credentials grant – the method the provider recommends –
and receives the URL and the credentials through the provider's standard environment
variables. The Terraform files therefore contain no URL and no secret, and the same
files work against any other Keycloak.

The **state** is stored in the cluster, as a Kubernetes Secret next to Keycloak. State
describes objects in Keycloak's database; keeping both in the same place means they
live and die together. Deleting the cluster or running `make reset` can never leave a
state file behind that describes a Keycloak which no longer exists.

Which **provider binary** Terraform runs is a per-command choice: the released one from
the registry, an exact released version, or the build in `.kindcloak/provider/`. The
mechanism is described in
[How source code reaches the cluster](how-source-reaches-the-cluster.md#the-provider).

## Scenarios

A scenario is a directory with optional files that hook into fixed points of a deploy:

```text
make deploy
  ├─ pre-deploy hooks      install what Keycloak depends on (operators, LDAP, CA …)
  ├─ resolve image         overlay hooks may add files to the image
  ├─ helm upgrade          chart values = defaults + scenario values + your values
  ├─ wait for rollout
  ├─ post-deploy hooks     things that need a running Keycloak
  └─ bootstrap             Terraform client
```

Scenarios are **composable** because they meet only in two places: the chart values,
where maps merge, and the fixed table of host ports, where each scenario has its own
entries. A scenario never patches another scenario or the core scripts.

Scenarios are **additive**. Switching one off stops Keycloak from using it but does not
uninstall its add-ons; that keeps switching fast and predictable. `make undeploy` and
`make down` are the ways to remove them.

The bundled scenarios each isolate one dimension in which real deployments differ from
a single pod: more than one node (`ha`), external systems (`ldap-mail`), the network
path (`tls`), and visibility (`observability`). `provider-acceptance` is different in
kind: it reproduces somebody else's test environment.

## What is deliberately not here

- **No Keycloak Operator.** See [Design decisions](design-decisions.md#own-helm-chart-instead-of-the-keycloak-operator).
- **No image registry.** Images are copied straight into the nodes.
- **No file watching or live reload.** The loop is explicit: build, then deploy.
- **No secrets management.** See [Security model](security.md).

## Related

- [Design decisions](design-decisions.md)
- [How source code reaches the cluster](how-source-reaches-the-cluster.md)
- [Ports and URLs](../reference/ports-and-urls.md)
