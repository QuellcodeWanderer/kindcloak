# How to install the prerequisites on Windows (WSL2)

kindcloak runs on Windows through the **Windows Subsystem for Linux 2**. You work in a
Linux shell; your browser and your IDE stay on Windows. There are no PowerShell scripts.

## 1. Install WSL2 with Ubuntu

In an administrator PowerShell:

```powershell
wsl --install -d Ubuntu
```

Restart if asked, then open **Ubuntu** from the Start menu and create your Linux user.
Everything from here on happens in that Ubuntu shell unless stated otherwise.

## 2. Install a container engine

Pick one.

**Docker Desktop for Windows** – install it on Windows, then enable
*Settings → Resources → WSL integration* for your Ubuntu distribution. Check in Ubuntu:

```bash
docker run --rm hello-world
```

**Docker Engine inside WSL** – follow step 1 of [Install on Linux](install-on-linux.md)
in the Ubuntu shell. This needs systemd, which current WSL versions enable by default.

## 3. Give WSL enough memory

By default WSL may use half of your RAM. If that is less than 6 GB, create
`%UserProfile%\.wslconfig` on Windows:

```ini
[wsl2]
memory=8GB
processors=4
```

Apply it from PowerShell with `wsl --shutdown`, then reopen Ubuntu.

## 4. Install the tools and raise the limits

Follow steps 2 to 4 of [Install on Linux](install-on-linux.md) in the Ubuntu shell.

## 5. Clone into the Linux filesystem

Clone kindcloak, Keycloak and the provider **inside WSL**, under your Linux home
directory – not under `/mnt/c/…`:

```bash
mkdir -p ~/src && cd ~/src
git clone https://github.com/QuellcodeWanderer/kindcloak.git
git clone https://github.com/keycloak/keycloak.git
git clone https://github.com/keycloak/terraform-provider-keycloak.git
```

Builds on `/mnt/c` are many times slower and file permissions do not behave as they
do on Linux. `make doctor` warns when the checkout is on the Windows filesystem.

## 6. Verify

```bash
cd ~/src/kindcloak
make doctor
```

It ends with `ok ready` and reports the platform as `linux/amd64 (WSL2)`. Continue with
[Your first lab](../tutorials/01-first-lab.md).

## Notes for Windows

- **Browser**: open `http://localhost:8080` in your Windows browser. WSL2 forwards
  `localhost` to the Linux side.
- **IDE**: open the projects through the WSL integration of your IDE (VS Code
  *Remote – WSL*, JetBrains *WSL* project location) so that it works on the Linux
  filesystem. For debugging, attach to `localhost:5005` as described in
  [Debug Keycloak with your IDE](debug-keycloak.md).
- **Line endings**: the repository forces LF for scripts through `.gitattributes`. If
  you see `$'\r': command not found`, the checkout was made by a Windows Git with
  `core.autocrlf=true`; clone again inside WSL.
- **After a Windows restart** start Docker (Desktop) again, then run `make up`; it
  reconnects to the existing cluster.
- **Native Windows** (PowerShell, Git Bash, without WSL) is not supported. See
  [Platform support](../reference/platform-support.md).

## Related

- [Tutorial: your first lab](../tutorials/01-first-lab.md)
- [Platform support](../reference/platform-support.md)
- [Platform differences](../explanation/platform-differences.md)
