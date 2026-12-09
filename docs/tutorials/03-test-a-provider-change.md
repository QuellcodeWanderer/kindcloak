# Tutorial: test a provider change

In this tutorial you build terraform-provider-keycloak from source and make Terraform
use your build instead of the released provider. You then change the provider and watch
Terraform pick the change up – the loop you use while you work on a change of your own.
At the end you build somebody else's pull request the same way.

It takes about fifteen minutes.

## Before you begin

- You have completed [Your first lab](01-first-lab.md).
- You have a clone of the provider next to your kindcloak checkout:

  ```bash
  git clone https://github.com/keycloak/terraform-provider-keycloak.git ../terraform-provider-keycloak
  ```

  Your clone can live anywhere; point `PROVIDER_SRC` at it (see
  [Configuration](../reference/configuration.md)).

- You have Go installed (`make doctor` tells you). The required version is in the
  provider's `go.mod`.

## 1. Start the lab and apply the demo configuration

```bash
make up
make tf-apply
```

The apply ends with `Apply complete!`. Terraform used the **released** provider from the
registry; that is the default.

## 2. Build the provider from source

```bash
make provider-build
```

```text
==> Building the provider from …/terraform-provider-keycloak (v5.10.0-23-g3b831d4)
 ok provider binary: .kindcloak/provider/terraform-provider-keycloak - use it with PROVIDER=local
```

The binary lives inside `.kindcloak/`. Nothing was installed on your system and nothing
changed in your Terraform configuration.

## 3. Run Terraform with your build

Add `PROVIDER=local` to any Terraform target:

```bash
make tf-plan PROVIDER=local
```

Terraform prints a warning before the plan:

```text
│ Warning: Provider development overrides are in effect
│
│ The following provider development overrides are set in the CLI configuration:
│  - keycloak/keycloak in …/.kindcloak/provider
```

That warning is your proof: this plan was computed by the binary you just built. The
plan itself reports `No changes`, because your build behaves like the release so far.

## 4. Change the provider

Make a change whose effect you can see in a plan. The demo configuration contains a
group membership mapper that relies on the provider's defaults. Change one of them.

Open `../terraform-provider-keycloak/provider/resource_keycloak_openid_group_membership_protocol_mapper.go`,
find the schema entry for `add_to_userinfo` and flip its default from `true` to `false`:

```go
			"add_to_userinfo": {
				Type:     schema.TypeBool,
				Optional: true,
				Default:  false,
			},
```

## 5. Rebuild and plan again

```bash
make provider-build
make tf-plan PROVIDER=local
```

The plan now shows a change that only your build can produce:

```text
  # keycloak_openid_group_membership_protocol_mapper.groups will be updated in-place
      ~ add_to_userinfo            = true -> false

Plan: 0 to add, 1 to change, 0 to destroy.
```

Compare with the released provider, which still has the old default:

```bash
make tf-plan
```

```text
No changes. Your infrastructure matches the configuration.
```

Two providers, one configuration, one Keycloak – that comparison is what the lab is for.

## 6. Do the same with somebody else's pull request

```bash
make provider-pr PR=1234
make tf-plan PROVIDER=local
```

`provider-pr` fetches the pull request into a separate clone inside `.kindcloak/` and
builds it there. Your clone in `../terraform-provider-keycloak` is not touched.

> [!CAUTION]
> Building a pull request runs its code on your machine. Read the diff first. See
> [Security model](../explanation/security.md).

## 7. Clean up

```bash
git -C ../terraform-provider-keycloak restore provider/resource_keycloak_openid_group_membership_protocol_mapper.go
make provider-clean
make tf-destroy
```

## What you have learned

- `make provider-build` builds the provider from `PROVIDER_SRC` into `.kindcloak/`.
- `PROVIDER=local` switches any Terraform target to that build; without it you get the
  released provider. Switching back and forth needs no re-configuration.
- `make provider-pr PR=…` builds a pull request without touching your clone.

## Where to go next

- [Use a locally built provider](../how-to/use-a-local-provider-build.md) – pinned releases, OpenTofu, running Terraform by hand.
- [Run the provider's acceptance tests](../how-to/run-provider-acceptance-tests.md)
- [Test a Keycloak change](02-test-a-keycloak-change.md) – combine both: a provider build against a Keycloak build.
