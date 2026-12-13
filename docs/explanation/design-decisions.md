# Design decisions

Why kindcloak is built the way it is, what was considered instead, and what each choice
costs. Read this before proposing a change in direction – or to decide whether the lab
fits your problem.

## kind instead of Docker Compose or another local Kubernetes distribution

Both Keycloak and the provider already ship a Docker Compose setup for development. They
are faster to start than a cluster. They cannot show what only Kubernetes shows: several
replicas that must find each other, rolling updates, probes, an ingress in front,
operators beside. Bugs in those areas are the ones that reach production unnoticed.

Among local Kubernetes options, kind was chosen because nodes are plain containers:
multi-node clusters are cheap, creation takes seconds, and it needs nothing but a
container engine on all three operating systems. minikube and k3d would work in
principle; supporting several would multiply the platform-specific code.

*Cost:* a kind cluster is not a production cluster. It has no cloud load balancer,
only a simple CNI and local-path storage. Network policies, storage classes or cloud integrations
cannot be tested faithfully.

## Own Helm chart instead of the Keycloak Operator

The Keycloak Operator is the recommended way to run Keycloak on Kubernetes, and it would
be closer to production. The lab uses its own small chart instead, for these reasons:

- **The operator is version-bound.** Operator and server are released together and the
  operator expects a matching server. A lab that runs arbitrary server versions – old
  releases, `main`, pull requests – would need to build and deploy a matching operator
  each time.
- **The operator makes decisions the lab wants to make itself.** It adds `--optimized` for
  custom images and sets pull policies that fight locally loaded images. Working against
  those defaults is more fragile than not having them.
- **A chart is transparent.** A Deployment with environment variables is easy to read,
  to change and to debug. When a test fails, there is one layer less to suspect.

*Cost:* operator code paths are not exercised, and pull requests against the operator
itself cannot be tested with the lab as it is. An `operator` scenario that builds the
operator from the same source tree is a natural extension.

The chart is intentionally not general-purpose. Do not use it outside the lab.

## Terraform on the host, not in the cluster

Running Terraform as a Job in the cluster would remove a prerequisite from the host. It
would also put a container build between every provider change and its test, hide
Terraform's output behind `kubectl logs`, and make attaching a debugger to the provider
awkward. The provider is the thing under test; it should run where its developer is.

*Cost:* Terraform (or OpenTofu) must be installed, and Keycloak must be reachable from
the host – which the fixed host ports provide.

## State in the cluster

Local state files are Terraform's default and the simplest thing that works. They break
the lab in a predictable way: delete the cluster, start a new one, and Terraform plans
against a state that describes objects which no longer exist.

Storing the state as a Secret in the Keycloak namespace ties its lifetime to the data it
describes. `make down` and `make reset` cannot forget it.

*Cost:* `terraform init` needs the cluster, and a configuration must declare the
`kubernetes` backend to be used with the lab.

## The newest provider, not a pinned one

The bundled configurations ask for the provider with `>= 5.0.0` and no upper limit, and
every init looks for a newer release. A lab for testing the provider should meet a new
release – a new major version included – on the day it appears, not after someone raised
a limit. `PROVIDER_VERSION` pins an exact version for the cases that need one.

*Cost:* a provider release can break the bundled configurations, and with them
kindcloak's own CI, without any change in this repository.

## `localhost` and fixed ports instead of host names and an ingress

Many local setups use a made-up host name, an ingress controller and a hosts-file entry
or a wildcard DNS service. Each of these is a platform difference: hosts files live in
different places and need administrator rights, on Windows there are two of them, and
public wildcard DNS for loopback addresses is blocked by common home routers.

`http://localhost:8080` needs none of that. Browsers treat `localhost` as a secure
context, so cookies and the admin console work over plain HTTP. It is also the address
that the provider's own tooling assumes.

*Cost:* the issuer in tokens depends on how Keycloak was reached, ports are fixed at
cluster creation, and tests that need a real host name need extra steps
([Use a custom host name](../how-to/use-a-custom-hostname.md)).

## Loading images instead of running a registry

See [How source code reaches the cluster](how-source-reaches-the-cluster.md#3-image--cluster-nodes).
In short: a registry is one more service with its own TLS and trust configuration on
every platform; copying the image has none.

*Cost:* loading a Keycloak image takes a few seconds per node and repeats for every
node of a multi-node cluster.

## Build on the host, with the project's own tooling

Keycloak is built with its Maven wrapper in its own source tree; the provider with `go
build` in its tree. kindcloak does not wrap these builds in containers by default and
does not copy sources.

This keeps builds incremental, keeps your IDE and the lab in agreement about what was
built, and avoids a second definition of "how to build Keycloak" that would drift from
upstream.

One thing is kept apart: Keycloak builds install their `999.0.0-SNAPSHOT` artifacts into
kindcloak's own Maven repository (`.kindcloak/maven`) instead of `~/.m2`, which is only
read. Otherwise every pull request you build would replace the snapshots that other
projects on your machine resolve.

*Cost:* you need a JDK for Keycloak and Go for the provider. For the provider there is
a container build (`PROVIDER_BUILD=docker`). For Keycloak there is none: its build
depends on native tools that a generic Maven image does not provide.

## Your sources next to the lab, kindcloak's inside it

Your own Keycloak and provider clones are expected next to the kindcloak checkout
(`../keycloak`, `../terraform-provider-keycloak`) – where most contributors already have
them – and can live anywhere through `KEYCLOAK_SRC` and `PROVIDER_SRC`. Clones of other
people's pull requests live in `.kindcloak/src/` and belong to kindcloak: it switches
them between pull requests and never touches your clones.

Everything in `.kindcloak/` is disposable on purpose; `make clean` deletes it without
asking. That is why the defaults do not point there: a lab-wide reset must never be able
to delete unpublished work.

*Cost:* a fresh machine needs two clones before `make kc` or `make provider-build` can
run, and the default layout assumes the three checkouts side by side.

## Non-optimized start

Starting Keycloak without `--optimized` makes every pod start slower by the time of an
augmentation run. In exchange, build-time options are just settings, provider JARs are
just files, and `make kc-patch` can exist. For a lab, turnaround of a change matters
more than the startup time of a pod.

*Cost:* startup behavior of an optimized image – what production runs – is not what
you measure here.

## bash and make instead of a compiled CLI

A lab like this is mostly orchestration of other tools. Shell scripts show exactly which
commands run; anyone who can use the lab can read and fix it. `make` provides a
discoverable command list and nothing else: the Makefile contains no logic.

The scripts are restricted to bash 3.2 so that macOS needs no extra shell, and avoid
tools that are not present on all three platforms.

*Cost:* no native Windows support (WSL2 is required), and shell is a poor language for
anything complicated. When a script grows beyond orchestration, that is a sign the
feature may not belong here.

## One set of scripts for all platforms

There is no PowerShell variant and no per-OS code path beyond a handful of checks in
`make doctor`. Linux containers are the common denominator: on macOS and Windows the
container engine provides a Linux VM, and inside it everything is the same.

*Cost:* Windows users must work inside WSL2.

## Scenarios are opt-in and additive

The default lab is the smallest thing that is useful, so that it starts in about a
minute on a laptop. Everything else is a scenario that you name when you need it.
Scenarios do not uninstall themselves when deselected; implicit teardown is slow and
surprising. `make undeploy` removes Keycloak together with what the active scenarios
installed, when you ask for it.

A scenario never needs a change outside its directory. When one scenario builds on
another, it calls the other's hooks instead of declaring a dependency: `mtls` reuses the
CA and proxy of `tls`, `provider-acceptance` the OpenLDAP of `ldap-mail`.

*Cost:* after experimenting with many scenarios a cluster carries leftovers, such as the
CRDs of the operators. `make down` is the full reset.

## Lab credentials are simple on purpose

See [Security model](security.md).

## Related

- [Architecture](architecture.md)
- [Security model](security.md)
