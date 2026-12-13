# Platform support

## Operating systems

| Platform | Status | Notes |
|---|---|---|
| macOS, Apple Silicon, Docker Desktop | **Tested** | The platform kindcloak is developed on. |
| Linux, x86_64 or arm64, Docker Engine | **Supported** | x86_64 is covered by the end-to-end workflows in CI (Ubuntu runner), including a weekly build of Keycloak from source; arm64 does not run there. |
| Windows 10/11 with WSL2 (Ubuntu), Docker Desktop or Docker Engine in WSL | **Supported, not yet verified** | Behaves like Linux. Please report what you find. |
| macOS, Intel | Expected to work | Same code path as Apple Silicon. |
| macOS with Colima | Expected to work | Not tested. |
| Podman instead of Docker | Not supported yet | kind supports Podman experimentally; the image loading in kindcloak has not been tried with it. |
| Windows without WSL (PowerShell, Git Bash) | Not supported | The scripts need a POSIX environment and Linux containers. |

**Tested** means the lab, the source builds and the bundled scenarios are run by hand on
that platform before each release. CI covers Linux only. **Supported** means
problems there are treated as bugs.

## Tools

`make doctor` checks the minimum versions of kind, Helm, Terraform and the JDK; those of
the other tools are not checked. The versions of kind,
kubectl, Helm and Terraform that kindcloak is developed with are pinned in `mise.toml`
(`mise install` installs them); Renovate keeps them current.

| Tool | Minimum | Needed for |
|---|---|---|
| Docker | engine with at least 6 GiB RAM | everything |
| kind | 0.27 | everything |
| kubectl | within one minor version of the cluster | everything |
| Helm | 3.14 | everything |
| Terraform | 1.6 | Terraform targets |
| OpenTofu | 1.6 | alternative to Terraform (`TF_BIN=tofu`) |
| bash | 3.2 (macOS); also tested with 5.x | everything |
| GNU make | 3.81 | everything |
| git, curl | any recent | pull requests, smoke test |
| JDK | 17, 21 or 25 | `make kc-build` on the host |
| Go | as required by the provider's `go.mod` | `make provider-build` on the host, acceptance tests |
| jq | any | scenario `provider-acceptance` |
| zip | any | first start of the scenario `provider-acceptance`: it builds the provider's example JARs, which also needs a JDK |
| openssl | any; the LibreSSL of macOS will do | smoke test of the scenario `tls` |

## Resources

Rough guidance, not measured limits:

| Lab | Memory for the container engine | Nodes |
|---|---|---|
| default | 6 GiB | 1 |
| `ldap-mail`, `tls` | 6 GiB | 1 |
| `observability` | 8 GiB | 1 |
| `ha` | 8 GiB | 4 |
| everything together | 12 GiB | 4 |

Building Keycloak from source needs about 4 GiB of free memory on top and, for the first
build, several gigabytes of disk for Maven and pnpm downloads.

## CPU architecture

Images built from source are built for the architecture of your machine. Released
Keycloak images and all images the scenarios pull are published for `amd64` and `arm64`.

## Keycloak and provider versions

kindcloak does not restrict versions; the defaults are in
[Configuration](configuration.md). Things that depend on the version:

| Feature | Requires |
|---|---|
| Health endpoints on the management port (9000) | Keycloak 25 or newer |
| `KC_BOOTSTRAP_ADMIN_*` | Keycloak 26 or newer |
| Clustering without extra configuration (`jdbc-ping`) | Keycloak 26 or newer |
| Scenarios `tls` and `mtls`: health and metrics stay on plain HTTP next to HTTPS (`http-management-scheme`) | Keycloak 26.4 or newer; older versions never become ready |
| Default features of the scenario `provider-acceptance` (`admin-fine-grained-authz:v2`) | Keycloak 26.2 or newer; `KEYCLOAK_FEATURES=preview` for older versions |
| `kc-admin-api` client scope for the Terraform client | added automatically where it exists |

Older Keycloak versions need different chart values and are not tested.

## Related

- [Install on macOS](../how-to/install-on-macos.md),
  [Linux](../how-to/install-on-linux.md), [Windows](../how-to/install-on-windows.md)
- [Platform differences](../explanation/platform-differences.md)
