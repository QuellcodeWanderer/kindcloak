# How to use a locally built provider

Use this to run Terraform with a terraform-provider-keycloak binary built from source,
and to compare it with released versions.

## Build and use your working copy

```bash
make provider-build
make tf-plan PROVIDER=local
make tf-apply PROVIDER=local
```

`provider-build` compiles the source tree in `PROVIDER_SRC` (default
`../terraform-provider-keycloak`) into `.kindcloak/provider/`. `PROVIDER=local` makes
the Terraform targets use that binary. Terraform confirms it with the warning
*Provider development overrides are in effect*.

Rebuild after every change to the provider; no `terraform init` is needed in between.

To use the local build for every command, put this into `config/local.env`:

```ini
PROVIDER=local
```

## Build a pull request

```bash
make provider-pr PR=1234
make tf-plan PROVIDER=local
```

The pull request is checked out in `.kindcloak/src/provider`, a clone that kindcloak
owns. Your own clone is not touched.

> [!WARNING]
> That clone is disposable: `make clean` deletes it, and the next `make provider-pr`
> refuses to switch while it has local changes. To build on a pull request, fetch it into
> your own clone instead:
>
> ```bash
> git -C ../terraform-provider-keycloak fetch origin pull/1234/head
> git -C ../terraform-provider-keycloak switch --detach FETCH_HEAD
> make provider-build
> ```

> [!CAUTION]
> Building a pull request executes its code on your machine. Read the diff first; see
> [Security model](../explanation/security.md).

## Compare with a released version

Without `PROVIDER=local` the released provider is used. Pin an exact version to compare
behaviour between releases:

```bash
make tf-plan PROVIDER_VERSION=5.9.0
make tf-plan PROVIDER_VERSION=5.10.0
make tf-plan PROVIDER=local
```

Leave `PROVIDER_VERSION` empty to use the newest version that the constraint in the
`.tf` files allows.

## Use your own Terraform configuration

Point `TF_DIR` at any directory with a Terraform configuration:

```bash
make tf-apply PROVIDER=local TF_DIR=~/src/my-keycloak-config
```

Two things make a configuration work with the lab:

- The `keycloak` provider block must not hard-code `url` or credentials; the lab passes
  them through the `KEYCLOAK_*` environment variables.
- The state backend must be `backend "kubernetes" {}` (configured by kindcloak at init
  time). Copy `terraform/base/versions.tf` as a starting point.

kindcloak writes two files into that directory:

- `.terraform.lock.hcl` – `terraform init` runs with `-upgrade`, so a lock file that you
  have committed is rewritten with the newest provider versions your constraints allow.
  Discard the change if you do not want it.
- `kindcloak_override.tf` – only while `PROVIDER_VERSION` is set; it pins that version.
  The next command without `PROVIDER_VERSION` removes it, and so does `make clean`. Keep
  it out of your commits.

## Run Terraform yourself

To run `terraform` directly – in your IDE, with extra flags, with a debugger attached to
the provider – load the lab's environment into your shell:

```bash
make tf-init PROVIDER=local
eval "$(make -s tf-env PROVIDER=local)"
cd terraform/base
terraform plan
```

`make tf-init` connects the configuration to its state in the cluster; run it again
after you changed `PROVIDER` or `PROVIDER_VERSION`. `make tf-env` prints the `KEYCLOAK_*`
variables, `TF_DATA_DIR` – the working directory of that init, which belongs to one
`TF_DIR` – and, for `PROVIDER=local`, `TF_CLI_CONFIG_FILE`. For another configuration
pass the same `TF_DIR` to both commands.

The provider reads more variables than these. The make targets drop `KEYCLOAK_USER`,
`KEYCLOAK_PASSWORD`, `KEYCLOAK_ACCESS_TOKEN`, the `KEYCLOAK_JWT_*` variables,
`KEYCLOAK_ADMIN_URL` and `KEYCLOAK_BASE_PATH`; a `terraform` that you start yourself
sees them. Unset them if your shell exports them from other work – with a user name and
a password the provider logs in with those instead of the lab's client.

Any other Terraform sub-command also works through make:

```bash
make tf ARGS="state list"
make tf ARGS="import keycloak_realm.this kindcloak"
```

## Use OpenTofu

```bash
make tf-plan TF_BIN=tofu PROVIDER=local
```

## Build without Go on the host

```bash
make provider-build PROVIDER_BUILD=docker
```

The provider is then cross-compiled for your operating system and CPU in a `golang`
container whose version is taken from the provider's `go.mod`.

## Go back to the released provider

Drop `PROVIDER=local`. To remove the binary: `make provider-clean`.

## Related

- [Run the provider's acceptance tests](run-provider-acceptance-tests.md)
- [How source code reaches the cluster](../explanation/how-source-reaches-the-cluster.md#the-provider)
