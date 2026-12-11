# Contributing to kindcloak

Thank you for considering a contribution. kindcloak is a small project with a narrow
goal: make it easy to run unreleased Keycloak and terraform-provider-keycloak code in a
local Kubernetes cluster. Contributions that serve this goal are welcome – bug reports,
platform fixes, scenarios, documentation.

By participating you agree to the [Code of Conduct](CODE_OF_CONDUCT.md).

## Where to report what

| You found … | Report it to |
|---|---|
| a problem or a missing piece in the lab itself (scripts, chart, scenarios, docs) | [kindcloak issues](../../issues) |
| a bug or a missing feature in Keycloak | [keycloak/keycloak](https://github.com/keycloak/keycloak/issues) |
| a bug or a missing feature in the Terraform provider | [keycloak/terraform-provider-keycloak](https://github.com/keycloak/terraform-provider-keycloak/issues) |
| a security problem in kindcloak | privately, see [SECURITY.md](SECURITY.md) |

The lab is meant to help you write a good upstream report: a reproduction that is three
`make` commands long is something maintainers can act on.

## Before you start

- For anything larger than a fix, open an issue first and describe what you want to
  change. It saves both sides work.
- Read [Design decisions](docs/explanation/design-decisions.md). Several things that
  look like omissions are deliberate.
- Working with a coding agent? Point it at [AGENTS.md](AGENTS.md).

## Development setup

You need what the lab needs (see the install guide for
[Linux](docs/how-to/install-on-linux.md), [macOS](docs/how-to/install-on-macos.md) or
[Windows](docs/how-to/install-on-windows.md)) plus, for the checks,
[shellcheck](https://www.shellcheck.net/) and
[actionlint](https://github.com/rhysd/actionlint).

```bash
make lint        # static checks; also run by CI
make up          # start a lab with your changes
make smoke       # end-to-end check of the running lab
```

`make lint` skips checks whose tool is missing, or that need a network it cannot reach,
and says so. CI runs it with `STRICT=1`, which turns a skipped check into a failure.

A pull request needs the checks of the **Lint** workflow – the static checks and, under
bash 3.2, a syntax check of all scripts and a run of two commands that need no cluster –
and **E2E result** to be green. The latter sums up
the end-to-end jobs, which run the lab with the default and the bundled scenarios `ha`,
`ldap-mail`, `tls`, `mtls` and `observability`; for a change to documentation only, they
are skipped. Not covered by CI, and therefore yours to run when you touch them: the
scenario `provider-acceptance`, `make provider-testacc`, `make kc-patch`, `make kc-pr`,
`make provider-pr`, image overlays, `make reset` and `make undeploy`. The weekly build of Keycloak from
source is not required: it runs when the build path changes and takes much longer.

## Rules for changes

**Scripts**

- bash, compatible with **bash 3.2**: no associative arrays, no `mapfile`, no
  `${var,,}`, careful with empty arrays under `set -u`.
- Only tools and options that exist on Linux **and** macOS. No GNU-only flags
  (`sed -i` without suffix, `date -d`, `readlink -f`, `base64 -w`).
- Source `scripts/lib/common.sh`; use its helpers for output and errors.
- Idempotent: every target can be run twice.
- State goes into `.kindcloak/` only.
- No setting may start with `KC_` – Keycloak reads those as its own configuration.
- Wait for readiness instead of sleeping or retrying blindly.
- The scripts run with `pipefail`. Do not end a pipeline with a command that stops
  reading early (`grep -q`, `head`, `awk '… exit'`): the writer then gets SIGPIPE and the
  pipeline fails at random. Use `grep … >/dev/null`, `awk 'NR == 1'` or a `found` flag.

**Chart and scenarios**

- The chart stays small. A value that only one scenario needs belongs in that scenario.
- A scenario lives entirely in its directory and has a `smoke.sh` that fails when the
  scenario is broken. See
  [Write your own scenario](docs/how-to/write-a-scenario.md).
- Pin every third-party version in `config/defaults.env`.

**Documentation**

- English (US spelling). The documentation follows
  [Diátaxis](https://diataxis.fr/): decide whether your text is a tutorial, a how-to
  guide, reference or explanation, and put it there. Do not mix kinds on one page.
- Every setting is listed in `docs/reference/configuration.md`, every make target in
  `docs/reference/make-targets.md`; `make lint` checks both.
- Commands you add or change in the documentation must have been run; the tutorials
  are walked through before each release. If something is known not to work
  on a platform, say so in
  [Platform support](docs/reference/platform-support.md).
- State platform differences explicitly for Linux, macOS and Windows (WSL2).

## Pull requests

- One topic per pull request.
- Describe how you tested, and on which platform. The template asks for it.
- Write the description without line breaks inside a paragraph or a list item. GitHub
  shows every line break in pull requests, issues, comments and release notes; it joins
  wrapped lines only in the Markdown files of the repository.
- Update the documentation and `CHANGELOG.md` in the same pull request.
- Keep the history readable; pull requests may be squashed on merge.
- Sign off every commit – see below.

## Sign off your commits (DCO)

Every commit needs a `Signed-off-by` line. With it you certify the
[Developer Certificate of Origin](https://developercertificate.org/): you wrote the
change, or otherwise have the right to submit it under the project's license. Use the
name you contribute under and an address you can be reached at; your GitHub noreply
address is fine.

Git adds the line for you:

```bash
git commit -s
```

Forgot it? Add it to the last commit, or to every commit of your branch, and push the
branch again with `--force-with-lease`:

```bash
git commit --amend -s --no-edit
git rebase --signoff main
```

## License

kindcloak is licensed under the [Apache License 2.0](LICENSE). By submitting a
contribution you agree that it is licensed under the same terms.
