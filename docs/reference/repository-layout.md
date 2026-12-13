# Repository layout

```text
kindcloak/
├── Makefile                     command surface; dispatches to scripts/
├── mise.toml                    optional pinned tool versions
├── config/
│   ├── defaults.env             every setting and pinned version
│   ├── local.env                your settings (ignored by Git, optional)
│   └── values.local.yaml        your Helm values (ignored by Git, optional)
├── scripts/
│   ├── lib/common.sh            configuration loading and shared helpers
│   ├── cluster.sh               doctor, cluster up/down/status, clean
│   ├── keycloak.sh              deploy, wait, info, logs, diagnose, reset, undeploy
│   ├── image.sh                 Maven build, image build, patch, overlay
│   ├── bootstrap.sh             creates the Terraform client in Keycloak
│   ├── tf.sh                    runs Terraform or OpenTofu against the lab
│   ├── provider.sh              provider build and acceptance tests
│   ├── src.sh                   pull request checkouts
│   ├── smoke.sh                 end-to-end check of a running lab
│   └── lint.sh                  static checks (also run by CI)
├── charts/keycloak/             Helm chart for Keycloak in the lab
├── scenarios/
│   ├── ha/                      three replicas, CloudNativePG
│   ├── ldap-mail/               OpenLDAP, Mailpit, Terraform example
│   ├── tls/                     cert-manager, Traefik, optional client certificates
│   ├── mtls/                    as tls, with client certificates required
│   ├── observability/           Prometheus, Grafana, Jaeger
│   └── provider-acceptance/     fixtures for the provider's acceptance tests
├── terraform/base/              demo realm; template for your own configuration
├── overlays/
│   ├── providers/               JARs to add to the Keycloak image
│   ├── themes/                  themes to add
│   └── data/                    files for /opt/keycloak/data
├── docs/
│   ├── README.md                index of the documentation
│   ├── tutorials/               learning by doing, start here
│   ├── how-to/                  guides for specific tasks
│   ├── reference/               settings, targets, ports, chart values, scenarios
│   └── explanation/             background and design decisions
├── .github/                     issue forms, pull request template, workflows;
│                                assets/ holds the logo, the README title and the demo recordings
└── .kindcloak/                  runtime state, ignored by Git (see below)
```

## `.kindcloak/`

```text
.kindcloak/
├── .kindcloak-state             marker: kindcloak created this directory (see KINDCLOAK_STATE)
├── kubeconfig                   the lab cluster's kubeconfig – ~/.kube/config is never touched
├── kind-config.yaml             the kind configuration the cluster was created with
├── cluster-id                   ID of the cluster's control-plane container: tells the lab's
│                                cluster from another one of the same name
├── credentials.env              generated admin password and client secret
├── scenarios                    the active scenarios
├── image                        the image the next deploy uses, when it differs from
│                                KEYCLOAK_IMAGE
├── image-src                    source tree the image was built from; make kc-patch checks it
├── kind-load.log                output of the last image load into the cluster nodes
├── maven/                       Maven repository of the Keycloak builds (MAVEN_REPO)
├── build/                       build contexts for images
├── provider/, dev.tfrc          local provider build and the Terraform CLI configuration
│                                that selects it
├── src/                         kindcloak's own clones for pull requests
├── tf/                          Terraform working data (TF_DATA_DIR), one directory per
│                                configuration
├── tf-overrides                 where a kindcloak_override.tf was written (PROVIDER_VERSION),
│                                so that make clean finds it outside the checkout
├── tls/                         CA and client certificate exported by the tls scenario
├── gocache/                     Go cache of PROVIDER_BUILD=docker
└── broken-links.txt, image-tags.txt, stale-tags.txt
                                 reports of the last make lint
```

`KINDCLOAK_STATE` moves this directory; see [Configuration](configuration.md).

## Conventions

- **Scripts** are bash, compatible with bash 3.2, and start by sourcing
  `scripts/lib/common.sh`. They take sub-commands (`cluster.sh up`) and read settings
  from the environment.
- **State** is written only below `.kindcloak/`. The exceptions are build outputs in the
  source trees you point kindcloak at (`target/` directories of Maven) and two files
  next to a Terraform configuration: the dependency lock file `.terraform.lock.hcl` that
  `terraform init` writes, and the generated `kindcloak_override.tf` while
  `PROVIDER_VERSION` is set. Git ignores both in this repository, but not in a directory
  of your own that `TF_DIR` names.
- **Scenario hooks** are the files described in
  [Write your own scenario](../how-to/write-a-scenario.md). A scenario never needs a
  change outside its directory.
- **YAML files** that GitHub reads are named as GitHub names them, with `.yml`: the
  workflows and the issue forms. Every other YAML file ends in `.yaml` – also where a
  tool accepts both, like `.github/actionlint.yaml`.
- **Documentation** follows [Diátaxis](https://diataxis.fr/); a page belongs to exactly
  one of the four kinds. `make lint` checks relative links and that every setting and
  make target is listed in the reference.

## Related

- [Write your own scenario](../how-to/write-a-scenario.md)
- [Configuration](configuration.md)
- [Design decisions](../explanation/design-decisions.md)
