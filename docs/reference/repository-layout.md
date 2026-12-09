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
└── .kindcloak/                  runtime state (ignored by Git)
```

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
- **Documentation** follows [Diátaxis](https://diataxis.fr/); a page belongs to exactly
  one of the four kinds. `make lint` checks relative links and that every setting and
  make target is listed in the reference.
