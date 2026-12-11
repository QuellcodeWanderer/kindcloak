# kindcloak documentation

The documentation is organized according to [Diátaxis](https://diataxis.fr/): four kinds
of pages for four different needs. Pick the kind that matches what you are doing right
now.

## Tutorials

*Learning-oriented. Follow them step by step; every step has a visible result.*

1. [Your first lab](tutorials/01-first-lab.md) – start the cluster, log in, apply Terraform.
2. [Test a Keycloak change](tutorials/02-test-a-keycloak-change.md) – get changed Keycloak source running in the cluster.
3. [Test a provider change](tutorials/03-test-a-provider-change.md) – run Terraform with a provider you built.

## How-to guides

*Task-oriented. You know what you want; these tell you how.*

Set up your machine

- [Install on Linux](how-to/install-on-linux.md)
- [Install on macOS](how-to/install-on-macos.md)
- [Install on Windows (WSL2)](how-to/install-on-windows.md)

Work on a change

- [Check your change before you open a pull request](how-to/check-a-change-before-a-pull-request.md)

Work on Keycloak

- [Build Keycloak from source and run it](how-to/build-keycloak-from-source.md)
- [Iterate quickly on a Java change](how-to/iterate-on-a-keycloak-change.md)
- [Add custom providers and themes](how-to/add-providers-and-themes.md)
- [Debug Keycloak with your IDE](how-to/debug-keycloak.md)
- [Switch between Keycloak versions](how-to/switch-keycloak-version.md)

Work on the Terraform provider

- [Use a locally built provider](how-to/use-a-local-provider-build.md)
- [Run the provider's acceptance tests](how-to/run-provider-acceptance-tests.md)

Shape the lab

- [Enable and combine scenarios](how-to/use-scenarios.md)
- [Write your own scenario](how-to/write-a-scenario.md)
- [Use a custom host name](how-to/use-a-custom-hostname.md)
- [Run Keycloak on an external database](how-to/use-an-external-database.md)
- [Run a second lab next to the first](how-to/run-a-second-lab.md)
- [Reset and clean up](how-to/reset-and-clean-up.md)
- [Troubleshoot](how-to/troubleshoot.md)

## Reference

*Information-oriented. Complete and dry.*

- [Make targets](reference/make-targets.md)
- [Configuration](reference/configuration.md)
- [Scenarios](reference/scenarios.md)
- [Ports and URLs](reference/ports-and-urls.md)
- [Chart values](reference/chart-values.md)
- [Platform support](reference/platform-support.md)
- [Repository layout](reference/repository-layout.md)

## Explanation

*Understanding-oriented. Background and reasons.*

- [Architecture](explanation/architecture.md)
- [How source code reaches the cluster](explanation/how-source-reaches-the-cluster.md)
- [Design decisions](explanation/design-decisions.md)
- [Platform differences](explanation/platform-differences.md)
- [Security model](explanation/security.md)
