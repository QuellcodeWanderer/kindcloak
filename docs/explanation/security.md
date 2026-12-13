# Security model

kindcloak is a tool for testing unreleased software on a developer machine. Its security
model is short: **the lab is insecure by design and must stay local; the code you build
with it is yours to vet.** This page explains what that means in practice.

## The lab is not hardened

Several things that would be unacceptable in production are deliberate here.

| What | Why it is acceptable in the lab |
|---|---|
| Plain HTTP by default | Everything is bound to the loopback interface. |
| Known or weak credentials: `keycloak`/`keycloak` for the database, `admin`/`admin` for Grafana, `admin` for LDAP, and in the `provider-acceptance` scenario `keycloak`/`password` for Keycloak itself | They protect nothing of value and make the lab reproducible. |
| The Terraform client has the `admin` role of the master realm | Terraform must be able to manage everything. |
| Generated admin password and client secret stored in plain text in `.kindcloak/credentials.env` and printed by `make info` | Convenience; they are valid only for this lab. |
| `hostname-strict=false`, development features, long token lifespans in some scenarios | The lab optimizes for testability. |
| A private certificate authority whose key lives in the cluster | It exists to issue lab certificates. |

None of this configuration should be copied to another environment. The Helm chart in
this repository is a lab chart, not a starting point for production.

## What keeps this contained

- **Loopback only.** Every published port binds to `127.0.0.1` (`LISTEN_ADDRESS`).
  Other machines on your network cannot reach the lab. Changing `LISTEN_ADDRESS` to
  `0.0.0.0` exposes an admin console with known credentials to your network – do not do
  that on a network you do not control.
- **Separate kubeconfig.** The lab's cluster credentials are in `.kindcloak/kubeconfig`.
  Your default kubeconfig is not modified, and every command names the context of the
  lab's cluster, so lab commands do not act on other clusters.
- **Its own cluster only.** A lab uses, resets and deletes only the cluster that was
  created from its state directory. A cluster of the same name that another checkout
  created is refused, not adopted.
- **Nothing leaves the machine.** kindcloak pushes no images, publishes nothing and
  sends no telemetry. Where a tool that a scenario installs would report its usage or
  ask its vendor for new versions – Grafana and Traefik do – the scenario switches that
  off. The lab downloads container images, Helm charts, Terraform providers and build
  dependencies from their usual sources.
- **State is disposable.** `make clean` removes the cluster and everything kindcloak
  stored in its state directory. Images it built stay in the local image store until you
  [remove them](../how-to/reset-and-clean-up.md).

Do not put real data into the lab: no production realm exports, no real user
directories, no real client secrets. If you import a realm for debugging, treat the
machine accordingly and clean up afterwards.

## The lab CA

The `tls` and `mtls` scenarios create a certificate authority and write its certificate
to `.kindcloak/tls/ca.crt`. Passing that file to `curl --cacert` or to the provider is
harmless. **Importing it into your operating system or browser trust store is not
harmless**:
whoever holds the CA key – anything with access to your cluster – could then issue
certificates your browser trusts for any site. If you import it for a test, remove it
afterwards, and never reuse the CA elsewhere.

## Building other people's code

This is the part of the model that needs your judgment.

`make kc-pr` and `make provider-pr` fetch a pull request and build it. Building is
executing: Maven runs plugins and scripts defined in the project, the JavaScript build
runs package scripts, `go build` and especially `go test` run arbitrary code. All of it
runs **on your machine, as your user**, with access to your files, your SSH keys and
your cloud credentials. The resulting Keycloak image then runs in your cluster, and the
provider binary runs on your host.

A pull request is an unreviewed proposal from someone you may not know. Therefore:

1. **Read the diff before you build it** – including changes to build files (`pom.xml`,
   `package.json`, `Makefile`, scripts, workflow files), not only the code you came for.
2. **Prefer pull requests from people and projects you have reason to trust**, and be
   more careful with first-time contributors and with changes to the build.
3. **Reduce what a build can reach** when in doubt: use a machine, VM or user account
   without credentials, or at least a shell without cloud and registry logins. The
   provider can be built in a container (`PROVIDER_BUILD=docker`), which limits the
   build to the source tree – but the resulting binary still runs on your host when
   Terraform starts it.
4. **Do not point the lab at anything real.** A provider under test, run with real
   credentials against a real Keycloak, can do real damage. The lab's Keycloak is the
   target; keep it that way.

The same applies, in weaker form, to your own unfinished code: the lab is where it is
supposed to misbehave.

kindcloak itself keeps pull request checkouts apart from your working clones (they live
under `.kindcloak/src/`), so that a checkout can never rewrite files in a repository
you work in. That is hygiene, not isolation.

## Supply chain of kindcloak itself

- Third-party charts and images are pinned to versions in `config/defaults.env`, the
  Grafana dashboards of the `observability` scenario to a commit.
  Updates arrive as reviewable pull requests. `postgres:19-alpine` is a moving tag, so
  its content can change without a pull request; new PostgreSQL major versions only
  come on request. Two images are named elsewhere: `PROVIDER_BUILD=docker` uses the
  `golang` image of the Go version in the provider's `go.mod`, and the bash 3.2 check
  in CI names its image in the workflow.
- `bitnamilegacy/openldap:2.6` comes from an archive repository that its publisher no
  longer updates: the image gets no security fixes and is not guaranteed to stay
  available. The lab uses it because the provider's own development setup does, and
  its acceptance tests are written against it. `OPENLDAP_IMAGE` selects another image.
- GitHub Actions in the workflows are pinned to commit SHAs, with the release tag as a
  comment. Renovate updates both.
- The node image is the one your `kind` binary ships with, unless you pin another.
- The scripts do not download and execute installers. Tools are installed by you, from
  the sources you choose.

## Reporting a vulnerability

See [SECURITY.md](../../SECURITY.md). Weak credentials and missing hardening **inside
the lab** are intended and not vulnerabilities; a way for the lab to affect something
outside itself – other clusters, files outside the checkout, the network – is.

## Related

- [Design decisions](design-decisions.md)
- [Ports and URLs](../reference/ports-and-urls.md)
- [Reset and clean up](../how-to/reset-and-clean-up.md)
