# ![kindcloak](.github/assets/kindcloak-lockup.svg)

[![Lint](https://github.com/QuellcodeWanderer/kindcloak/actions/workflows/lint.yml/badge.svg)](https://github.com/QuellcodeWanderer/kindcloak/actions/workflows/lint.yml)
[![End to end](https://github.com/QuellcodeWanderer/kindcloak/actions/workflows/e2e.yml/badge.svg)](https://github.com/QuellcodeWanderer/kindcloak/actions/workflows/e2e.yml)
[![Keycloak from source](https://github.com/QuellcodeWanderer/kindcloak/actions/workflows/keycloak-from-source.yml/badge.svg)](https://github.com/QuellcodeWanderer/kindcloak/actions/workflows/keycloak-from-source.yml)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue.svg)](LICENSE)

**A local Kubernetes lab for [Keycloak](https://github.com/keycloak/keycloak) and
[terraform-provider-keycloak](https://github.com/keycloak/terraform-provider-keycloak):
run your own changes, other people's pull requests or your Terraform configuration in a
real cluster – with replicas, LDAP, TLS and monitoring when you need a setup close to
production.**

kindcloak starts a [kind](https://kind.sigs.k8s.io/) cluster on your machine, runs Keycloak
in it and configures that Keycloak with Terraform. The interesting part is what you can
swap in:

- **Keycloak built from a source tree** – your working copy or any pull request – instead
  of a released image. → [Build Keycloak from source](docs/how-to/build-keycloak-from-source.md)
- **A provider binary built from a source tree** – your working copy or any pull request –
  instead of a released provider. → [Use a locally built provider](docs/how-to/use-a-local-provider-build.md)
- **Scenarios** that turn the single-pod default into something closer to a real setup:
  three clustered replicas on a replicated PostgreSQL, LDAP and mail, TLS and mutual TLS,
  metrics, dashboards and traces. → [Enable and combine scenarios](docs/how-to/use-scenarios.md)

```console
$ make up                 # cluster + released Keycloak, about a minute
$ make tf-apply           # demo realm through the released provider
$ make provider-build     # build ../terraform-provider-keycloak
$ make tf-plan PROVIDER=local
$ make reset              # a build of main needs an empty database
$ make kc                 # build ../keycloak, load the image, roll it out
```

![Terminal recording: make kc-pr builds and runs a Keycloak pull request, make provider-pr builds a provider pull request, make tf-apply PROVIDER=local runs Terraform through that build](.github/assets/demo-pr.gif)

It runs on **Linux**, **macOS** and **Windows (through WSL2)**.

## Who is this for

- **Contributors to Keycloak or to the provider** who want to see a change, their own or
  somebody else's, in a cluster before it is merged.
- **Teams that manage Keycloak with Terraform** and want to try their configuration
  against the next Keycloak release or the nightly build before they upgrade.
  → [Switch between Keycloak versions](docs/how-to/switch-keycloak-version.md)
- **Anyone who needs to reproduce a problem** that only shows with several replicas, a
  proxy in front, LDAP or TLS – in a form that fits into an upstream bug report.

If a single Keycloak container is enough for your test, the Docker Compose setups that
Keycloak and the provider ship are faster to start.
[Design decisions](docs/explanation/design-decisions.md) explains the trade-off.

> [!WARNING]
> kindcloak is a test lab. It uses fixed or generated throw-away credentials, plain HTTP
> by default and development settings. Never expose it to a network and never copy its
> configuration into production. See [Security model](docs/explanation/security.md).

## Quick start

1. Install the prerequisites for your platform:
   [Linux](docs/how-to/install-on-linux.md) ·
   [macOS](docs/how-to/install-on-macos.md) ·
   [Windows](docs/how-to/install-on-windows.md)
2. Clone this repository next to your Keycloak and provider checkouts (the default
   source paths are `../keycloak` and `../terraform-provider-keycloak`; both are optional
   and [configurable](docs/reference/configuration.md)).
3. Check your machine and start the lab:

   ```bash
   make doctor
   make up
   ```

4. Open <http://localhost:8080/admin>. `make info` prints the admin password.

Then pick what you want to do:

| I want to … | Start here |
|---|---|
| see the lab working end to end | [Your first lab](docs/tutorials/01-first-lab.md) |
| run my own Keycloak change or somebody's pull request in a cluster | [Test a Keycloak change](docs/tutorials/02-test-a-keycloak-change.md) |
| try my own provider change or somebody's pull request against a real Keycloak | [Test a provider change](docs/tutorials/03-test-a-provider-change.md) |
| check my change in a realistic setup before I open a pull request | [Check your change before a pull request](docs/how-to/check-a-change-before-a-pull-request.md) |

## Documentation

The documentation is split into tutorials to learn by doing, how-to guides for specific
tasks, reference pages to look things up and explanations of the reasons behind them
([Diátaxis](https://diataxis.fr/)). [docs/README.md](docs/README.md) lists every page.

## What is in the box

| Path | Purpose |
|---|---|
| `Makefile` | The command surface. `make help` lists every target. |
| `scripts/` | What the targets run. Plain bash, compatible with bash 3.2. |
| `config/defaults.env` | Every setting and every pinned version, with comments. |
| `charts/keycloak/` | A small Helm chart for Keycloak in the lab. |
| `scenarios/` | Optional building blocks: `ha`, `ldap-mail`, `tls`, `mtls`, `observability`, `provider-acceptance`. |
| `terraform/base/` | A demo realm to apply, and a starting point for your own configuration. |
| `overlays/` | Drop provider JARs or themes here to have them baked into the image. |
| `docs/` | Tutorials, how-to guides, reference and explanation. |

## Contributing

Bug reports, scenario ideas and pull requests are welcome. Read
[CONTRIBUTING.md](CONTRIBUTING.md) first; it explains how to run the checks locally.
Please report security problems as described in [SECURITY.md](SECURITY.md).

kindcloak is maintained in spare time, on a best-effort basis. A weekly run checks that
the lab still works with the current upstream releases.

## License and trademarks

kindcloak is licensed under the [Apache License 2.0](LICENSE).

kindcloak is an independent community project. It is not affiliated with, endorsed by or
sponsored by the Keycloak project, the Cloud Native Computing Foundation or HashiCorp.
"Keycloak" is a trademark of The Linux Foundation; "Terraform" is a trademark of
HashiCorp, Inc.
