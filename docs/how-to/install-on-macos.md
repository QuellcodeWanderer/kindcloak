# How to install the prerequisites on macOS

This guide gets a Mac (Apple Silicon or Intel) ready for kindcloak. It assumes
[Homebrew](https://brew.sh/).

## 1. Install a container engine

Pick one.

**Docker Desktop**

```bash
brew install --cask docker
```

Start Docker Desktop, then open *Settings → Resources* and give it at least **6 GB** of
memory (8 GB or more if you plan to use the `ha` or `observability` scenario).

**Colima** (no desktop application)

```bash
brew install colima docker
colima start --cpu 4 --memory 8
```

## 2. Install the command-line tools

```bash
brew install kind kubectl helm make git
brew tap hashicorp/tap && brew install hashicorp/tap/terraform
```

If you prefer the exact versions kindcloak is developed with, clone kindcloak as the
[README](../../README.md#quick-start) describes and run in the checkout:

```bash
brew install mise
mise install            # reads mise.toml of the checkout
```

## 3. Install what you need to build from source

Only needed for the workflows you actually use:

| To build | Install | Or avoid it with |
|---|---|---|
| Keycloak | `brew install openjdk@21` (JDK 17, 21 or 25) | – |
| the provider | `brew install go` | `PROVIDER_BUILD=docker` |
| the provider's acceptance fixtures | `brew install jq`, and a JDK as for Keycloak (`zip` ships with macOS) | – |

## 4. Verify

In your kindcloak checkout:

```bash
make doctor
```

It ends with `ok ready`. Continue with [Your first lab](../tutorials/01-first-lab.md).

## Notes for macOS

- **Apple Silicon**: everything runs natively as `arm64`. Images you build from source
  are `arm64` images; they are meant for your local cluster, not for publishing.
- **bash**: the scripts work with the bash 3.2 that ships with macOS. You do not need a
  newer bash.
- **Containers run in a Linux VM.** Memory and CPU limits are those of the VM, not of
  your Mac; `make doctor` reports what the VM has. See
  [Platform differences](../explanation/platform-differences.md).
- **Ports 5000 and 7000** are used by AirPlay on recent macOS versions. kindcloak does not
  use them by default; keep that in mind when you change ports.

## Related

- [Tutorial: your first lab](../tutorials/01-first-lab.md)
- [Platform support](../reference/platform-support.md)
- [Platform differences](../explanation/platform-differences.md)
