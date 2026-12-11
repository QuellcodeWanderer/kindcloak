# Tutorial: your first lab

In this tutorial you start a Kubernetes cluster on your machine, run a released Keycloak
in it, log in, and create a realm with Terraform. At the end you know the four commands
you will use every day.

It takes about ten minutes. Most of that is waiting for downloads the first time.

## Before you begin

You need a container engine, `kind`, `kubectl`, `helm` and `terraform`. If you have not
installed them yet, follow the page for your platform first:
[Linux](../how-to/install-on-linux.md), [macOS](../how-to/install-on-macos.md) or
[Windows](../how-to/install-on-windows.md).

All commands run in the root of your kindcloak checkout.

## 1. Check your machine

```bash
make doctor
```

You see one line per check and, at the end:

```text
 ok ready
```

If the last line starts with `error` instead, fix what the `warn` lines above it report;
each message tells you what is missing. A `warn` that says *only needed …* – for Go, a
JDK or openssl – can wait: this tutorial does not use them.

## 2. Start the lab

```bash
make up
```

This creates a kind cluster named `kindcloak`, installs Keycloak and PostgreSQL in the
namespace `keycloak`, waits until Keycloak is ready and creates a client that Terraform
will use. When it is done you see a summary:

```text
  Keycloak        http://localhost:8080
  Admin console   http://localhost:8080/admin   (admin / 3f9c…)
  Health/metrics  http://localhost:9000/health/ready  http://localhost:9000/metrics
  Image           quay.io/keycloak/keycloak:26.8.2
  Scenarios       none
  kubectl         export KUBECONFIG=…/kindcloak/.kindcloak/kubeconfig
```

The admin password was generated for you. `make info` prints the summary again whenever
you need it.

## 3. Log in

Open <http://localhost:8080/admin> and sign in with the user and password from the
summary. You are looking at the admin console of a Keycloak that runs in a pod.

Have a look at that pod:

```bash
make status
```

Among the pods are `keycloak-…` and `keycloak-postgres-0` in the namespace `keycloak`,
both `Running`.

## 4. Configure Keycloak with Terraform

The directory `terraform/base` contains a small configuration: a realm, two roles, a
group, a user and an OpenID Connect client.

```bash
make tf-apply
```

Terraform downloads the released Keycloak provider, shows what it creates and reports,
just before its outputs:

```text
Apply complete! Resources: 11 added, 0 changed, 0 destroyed.
```

Go back to the admin console and click *Manage realms* at the top of the menu on the
left. There is a new realm named **kindcloak**. Open it and look at *Users*: **ponder** is
there, and he is a member of the group **faculty**.

## 5. Change something

Open `terraform/base/main.tf` and change the display name of the realm:

```hcl
  display_name = "My first kindcloak realm"
```

See what Terraform would do, then do it:

```bash
make tf-plan
make tf-apply
```

The plan shows exactly one change, `display_name`. After the apply, reload the admin
console: the realm now carries the new name.

## 6. Stop

Remove what Terraform created, then delete the cluster:

```bash
make tf-destroy
make down
```

`make down` deletes the cluster with everything in it. Your checkout is unchanged, apart
from the edit you made in step 5.

## What you have learned

- `make doctor` checks the machine, `make up` starts the lab, `make info` shows where it is.
- Keycloak is reachable on `http://localhost:8080` without touching your hosts file.
- `make tf-plan` and `make tf-apply` run Terraform against the lab with the right
  credentials already set.
- `make down` removes the cluster with everything in it.

## Where to go next

- [Test a Keycloak change](02-test-a-keycloak-change.md) – replace the released image with one you built.
- [Test a provider change](03-test-a-provider-change.md) – replace the released provider with one you built.
- [Enable and combine scenarios](../how-to/use-scenarios.md) – more than one pod.
