# Make targets

Every target accepts settings on the command line, for example
`make up SCENARIOS="tls" HTTP_PORT=9080`. Settings are described in
[Configuration](configuration.md). `make help` prints this list in short form.

Targets are idempotent: running one twice does no harm.

## Lab

| Target | Effect |
|---|---|
| `make help` | Lists all targets. |
| `make doctor` | Checks tools and their versions, the container engine and its memory, free host ports, platform limits and the source directories. Exits non-zero when a required tool is missing, does not run or is too old, when the container engine does not answer or has less than 6 GiB of memory, or when a host port is taken. Host ports are not checked while the cluster exists. |
| `make cluster` | Creates the kind cluster if it does not exist, otherwise reconnects to it. Does not deploy anything. |
| `make up` | `make cluster`, then `make deploy`. |
| `make deploy` | Runs the scenarios' `pre-deploy` hooks, resolves the image (building the overlay and loading local images into the nodes), installs or upgrades the Keycloak chart, waits for the rollout, runs the `post-deploy` hooks, creates the Terraform client and prints the summary. What the chart sets wins: a field of its objects that was changed with `kubectl` (replicas, image, …) is set back. |
| `make info` | Prints URLs, admin credentials, the image of the next deploy and the active scenarios. |
| `make status` | `kubectl get nodes` and `kubectl get pods` for all namespaces. |
| `make logs` | Keycloak logs. `TAIL=<n>` (default 200), `FOLLOW=1` to stream. |
| `make diagnose` | Pods of the Keycloak namespace, recent warning events and the last log lines of every pod that is not ready. |
| `make smoke` | Checks that Keycloak answers, that the Terraform client can get a token, and runs the `smoke` hooks of the active scenarios. |
| `make reset` | Uninstalls Keycloak, deletes its database volumes and the Terraform state stored in the cluster. Keeps the cluster and scenario add-ons. |
| `make undeploy` | `make reset`, then the `uninstall` hooks of the active scenarios, in reverse order. Forgets the scenario selection. |
| `make down` | Deletes the cluster and the state that only made sense for it (kubeconfig, exported certificates, scenario selection). A cluster of that name that another checkout created is left alone. |
| `make clean` | `make down`, then deletes the state directory (`.kindcloak/`, or `KINDCLOAK_STATE`) and generated Terraform override files. |

## Keycloak from source

| Target | Effect |
|---|---|
| `make kc` | `kc-build`, `kc-image`, `kc-deploy`. |
| `make kc-build` | Builds the server distribution in `KEYCLOAK_SRC` with the Maven wrapper. `MVN_ARGS` adds arguments. Needs a JDK on the host. |
| `make kc-image` | Builds `kindcloak/keycloak:<branch>-<commit>` from the distribution, using `quarkus/container/Dockerfile` of `KEYCLOAK_SRC`. A modified working tree adds `-dirty-<timestamp>` to the tag. Makes this image the one the next deploy uses. |
| `make kc-deploy` | Same as `make deploy`. |
| `make kc-patch` | Builds the modules in `MODULES` (space separated directories), layers their JARs over the current source-built image as `…-patch-<timestamp>` and deploys it. |
| `make kc-pr` | Checks out pull request `PR` of `KEYCLOAK_REPO_URL` in `.kindcloak/src/keycloak` and runs `make kc` on it. |
| `make kc-release` | Forgets the remembered image – built from source or named with `KEYCLOAK_IMAGE` earlier – and deploys `KEYCLOAK_IMAGE`. |

## Terraform and the provider

| Target | Effect |
|---|---|
| `make tf-init` | Initializes `TF_DIR`. Runs automatically when the provider mode, the pinned version or the cluster has changed. Further arguments for `terraform init` go through `make tf ARGS="init …"`. |
| `make tf-plan` | `terraform plan` in `TF_DIR`. |
| `make tf-apply` | `terraform apply -auto-approve` in `TF_DIR`. |
| `make tf-destroy` | `terraform destroy -auto-approve` in `TF_DIR`. |
| `make tf` | Runs `terraform <ARGS>` in `TF_DIR`, for example `ARGS="state list"`. |
| `make tf-env` | Prints `export` lines with the environment the Terraform targets use, including `TF_DATA_DIR` of `TF_DIR`. |
| `make provider-build` | Builds the provider in `PROVIDER_SRC` into `.kindcloak/provider/` and writes the CLI configuration that `PROVIDER=local` uses. `PROVIDER_BUILD=docker` builds in a container. |
| `make provider-pr` | Checks out pull request `PR` of `PROVIDER_REPO_URL` in `.kindcloak/src/provider` and runs `make provider-build` on it. |
| `make provider-testacc` | Runs `go test ./provider` in `PROVIDER_SRC` with `TF_ACC=1` against the lab. `TESTARGS`, `TESTPKG`, `TEST_PARALLEL`, `TEST_TIMEOUT`. While the lab CA and client certificate of the scenario `tls` or `mtls` are in `.kindcloak/tls/`, it also passes them. |
| `make provider-clean` | Deletes the local provider build. |

All Terraform targets honor `PROVIDER`, `PROVIDER_VERSION`, `TF_BIN`, `TF_DIR`,
`TF_PARALLELISM` and `KINDCLOAK_URL`.

## Development of kindcloak

| Target | Effect |
|---|---|
| `make lint` | Shell syntax, shellcheck, chart rendering for every scenario, Terraform formatting and validation, workflow linting, relative links in the documentation, and completeness of the reference pages. Tools that are not installed are skipped, and so is the Terraform validation when `terraform init` fails (no network); `STRICT=1` makes both an error. `LINT_IN_CONTAINER=1` runs shellcheck and actionlint from their pinned container images even when they are installed, as CI does; `LINT_TF_VALIDATE=0` leaves out the Terraform validation. |

## Related

- [Configuration](configuration.md)
- [Scenarios](scenarios.md)
