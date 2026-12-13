# How to install the prerequisites on Linux

This guide gets a Linux machine (x86_64 or arm64) ready for kindcloak. For Windows with
WSL2, use [Install on Windows](install-on-windows.md) instead; it builds on this page.

## 1. Install a container engine

Install **Docker Engine** from your distribution or from
<https://docs.docker.com/engine/install/>, then allow your user to use it without `sudo`:

```bash
sudo usermod -aG docker "$USER"
newgrp docker
docker run --rm hello-world
```

Docker Desktop for Linux works too. Podman is not tested; see
[Platform support](../reference/platform-support.md).

## 2. Install the command-line tools

You need `kind`, `kubectl`, `helm`, `terraform` (or `tofu`), `git`, `make` and `curl`.

**With mise** (installs the exact versions kindcloak is developed with, into your home
directory):

Install [mise](https://mise.jdx.dev/getting-started.html), clone kindcloak as the
[README](../../README.md#quick-start) describes, and run in the checkout:

```bash
mise install            # reads mise.toml of the checkout
```

**Without mise**, use the installation instructions of each tool:
[kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation),
[kubectl](https://kubernetes.io/docs/tasks/tools/),
[Helm](https://helm.sh/docs/intro/install/),
[Terraform](https://developer.hashicorp.com/terraform/install).

`git`, `make` and `curl` come from your package manager:

```bash
sudo apt-get install -y git make curl      # Debian, Ubuntu
sudo dnf install -y git make curl          # Fedora, RHEL
```

## 3. Install what you need to build from source

Only needed for the workflows you actually use:

| To build | Install | Or avoid it with |
|---|---|---|
| Keycloak | JDK 17, 21 or 25 | – |
| the provider | Go (version from the provider's `go.mod`) | `PROVIDER_BUILD=docker` |
| the provider's acceptance fixtures | `jq`, `zip` and a JDK as for Keycloak | – |

## 4. Raise the inotify limits

Clusters with several nodes run out of inotify watches with the default limits. The
symptom is nodes that never become ready.

```bash
sudo tee /etc/sysctl.d/99-kindcloak.conf <<'EOF'
fs.inotify.max_user_watches = 524288
fs.inotify.max_user_instances = 512
EOF
sudo sysctl --system
```

## 5. Verify

In your kindcloak checkout:

```bash
make doctor
```

It ends with `ok ready`. Continue with [Your first lab](../tutorials/01-first-lab.md).

## Notes for Linux

- **Rootless Docker** works; kindcloak only publishes ports above 1024.
- **Firewalls**: every port is published on `127.0.0.1` only. Nothing needs to be opened.
- **SELinux**: with `PROVIDER_BUILD=docker` the source tree is bind-mounted into a
  container. On enforcing systems you may have to relabel it or build on the host instead.

## Related

- [Tutorial: your first lab](../tutorials/01-first-lab.md)
- [Platform support](../reference/platform-support.md)
- [Platform differences](../explanation/platform-differences.md)
