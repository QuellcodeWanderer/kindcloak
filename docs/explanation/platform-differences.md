# Platform differences

kindcloak uses the same scripts on Linux, macOS and Windows. That works because the lab
runs in Linux containers everywhere. What differs is where those containers run and how
your tools reach them. This page explains the differences that you will notice.

## Where the containers run

| | Linux | macOS | Windows |
|---|---|---|---|
| Container engine runs | directly on your kernel | in a Linux VM (Docker Desktop, Colima) | in the WSL2 VM |
| Your shell runs | on the host | on the host (macOS) | **inside** the WSL2 VM (Linux) |
| Cluster nodes are | containers on the host | containers in the VM | containers in the WSL2 VM |

On **Linux** there is no boundary: containers share your kernel and memory and get native
filesystem performance.

On **macOS** the engine runs in a virtual machine. Your shell, Maven and Go run natively
on macOS; images and the cluster live in the VM. The VM has its own memory and CPU
allowance, which is why `make doctor` reports the engine's memory rather than your
Mac's.

On **Windows** the shell itself is inside the Linux VM. From kindcloak's point of view a
WSL2 distribution *is* Linux; the Windows side contributes the browser and the IDE.

The steps for each platform are in the installation guides for
[Linux](../how-to/install-on-linux.md), [macOS](../how-to/install-on-macos.md) and
[Windows](../how-to/install-on-windows.md).

## Resources

| | Linux | macOS | Windows (WSL2) |
|---|---|---|---|
| Memory available to the cluster | all host memory | what the VM is given (settings of Docker Desktop, `colima start --memory`) | what WSL is given (`.wslconfig`), by default a share of host memory |
| Typical symptom when short | host swaps | pods stay `Pending` or get killed | same as macOS |

Builds from source run outside the VM on macOS but inside it on Windows. On Windows the
Maven build and the cluster therefore compete for the same memory budget. How much memory
each kind of lab needs is listed under
[Platform support](../reference/platform-support.md#resources).

## Filesystems

A source build reads and writes tens of thousands of small files, so filesystem speed
decides build time.

- **Linux:** native.
- **macOS:** native, because the build runs on macOS itself. Only the finished archive
  is sent to the engine when the image is built.
- **Windows:** native **if the checkout is inside the WSL filesystem** (`~/src/…`).
  A checkout under `/mnt/c/…` crosses the VM boundary for every file operation and is
  many times slower; file permissions and symbolic links also behave differently there.
  This is the single most important rule on Windows.

Line endings are a Windows-only concern. Scripts that run in Linux must have LF endings;
`.gitattributes` enforces that regardless of your Git configuration.

Case sensitivity differs as well: macOS filesystems are usually case-insensitive, Linux
is not. kindcloak's own files do not depend on it.

## Names and addresses

The lab publishes its ports on `127.0.0.1` of the machine the container engine runs
on. Whether your browser's `localhost` is the same `localhost` depends on the platform.

| | Linux | macOS | Windows |
|---|---|---|---|
| `localhost:8080` from your shell | direct | forwarded by the engine | direct (shell is in WSL) |
| `localhost:8080` from your browser | direct | forwarded by the engine | forwarded from Windows to WSL2 |
| Hosts file for custom names | `/etc/hosts` | `/etc/hosts` | two: Windows' for the browser, WSL's for the shell |

This is the main reason the lab defaults to `localhost` and plain ports: it is the one
address that works identically everywhere without configuration. As soon as a custom
host name is involved, the platforms diverge; see
[Use a custom host name](../how-to/use-a-custom-hostname.md).

Reaching the host **from** a pod (for example a callback to an application you run
locally) is also platform-specific: Docker Desktop provides `host.docker.internal`, a
plain Linux engine does not by default. The bundled scenarios never need it.

## CPU architecture

| | Typical architecture |
|---|---|
| Linux | `amd64`, increasingly `arm64` |
| macOS | `arm64` (Apple Silicon), `amd64` (Intel) |
| Windows | `amd64` |

Images are built for the architecture of the engine. That is invisible as long as every
image the lab uses is published for both architectures, which is true for Keycloak and
for the bundled scenarios. It becomes visible when you add an image of your own that
exists for one architecture only: it will run slowly under emulation or not at all.

The provider binary is built for your **host** operating system and architecture
(`darwin/arm64` on a Mac, `linux/amd64` in WSL2), because Terraform runs there and not
in the cluster.

## Shell and tools

- **bash:** macOS ships bash 3.2. The scripts restrict themselves to it.
- **Core utilities:** macOS has BSD variants of `sed`, `date`, `base64` and friends;
  Linux has GNU. The scripts use only the common subset.
- **make:** GNU make 3.81 (macOS) or newer.
- **Kernel limits:** Linux and WSL2 apply inotify limits that multi-node clusters can
  exceed; `make doctor` checks them. macOS users never see this because the limit lives
  in the engine's VM, which ships with suitable values.

## After a restart

| | What survives | What to do |
|---|---|---|
| Linux | the cluster, if the Docker service starts on boot | `make up` reconnects |
| macOS | the cluster, once Docker Desktop or Colima is started again | start the engine, `make up` |
| Windows | the cluster, once Docker is running in WSL again | start Docker Desktop (or the service), `make up` |

`make up` is safe to run at any time: it creates what is missing and waits for what is
starting.

## What is the same everywhere

Everything inside the cluster: Kubernetes version, Keycloak, the database, the
scenarios, addresses between pods. A problem that you can reproduce in the lab on one
platform will reproduce on the others, which is what makes the lab useful for sharing
reproductions in pull request discussions.

## Related

- [Platform support](../reference/platform-support.md)
- [Install on macOS](../how-to/install-on-macos.md),
  [Linux](../how-to/install-on-linux.md), [Windows](../how-to/install-on-windows.md)
