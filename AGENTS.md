# AGENTS.md

Notes for coding agents working on kindcloak. Humans start with
[CONTRIBUTING.md](CONTRIBUTING.md); its rules apply to agents as well. This file only adds
what is easy to get wrong.

## What this is

A local lab: a kind cluster, a small Helm chart for Keycloak, and bash scripts behind a
Makefile that build Keycloak and terraform-provider-keycloak from source and run them in
the cluster. There is no application code and no unit test suite; correctness is checked
by `make lint` and by running the lab. Start with
[Repository layout](docs/reference/repository-layout.md) and
[Design decisions](docs/explanation/design-decisions.md) – several apparent omissions are
deliberate.

## Checks

| Command | What it needs | Time |
|---|---|---|
| `make lint STRICT=1` | Docker for shellcheck and actionlint, Helm, Terraform; network for `terraform init` | about a minute |
| `make up` then `make smoke` | Docker with at least 6 GiB; creates or reuses the user's cluster | minutes |
| `make kc` | a Keycloak checkout in `KEYCLOAK_SRC`, a JDK | a few minutes; much longer while Maven fills its cache |

Run `make lint STRICT=1` after every change; CI runs that with `LINT_IN_CONTAINER=1`,
which takes shellcheck and actionlint from their pinned images even when they are
installed. A change to a script,
the chart or a scenario is only verified once the affected lab path has run – say so if
you could not run it.

## Do not destroy the user's lab

The lab on this machine is the user's. Ask before running anything that deletes state:
`make down`, `make clean`, `make reset`, `make undeploy`, or `make up` with a different
`SCENARIOS` that needs an empty database (`provider-acceptance`). `make reset` deletes the
Keycloak database and the Terraform state.

A second cluster (`CLUSTER_NAME=...`) does not avoid this by itself: it also needs its own
`KINDCLOAK_STATE` – `make down` deletes the kubeconfig and Terraform files of the state
directory – and other host ports, because every cluster publishes all ten. See
[Run a second lab](docs/how-to/run-a-second-lab.md).

## Traps

- **bash 3.2.** No associative arrays, `mapfile`, `${var,,}`; no GNU-only options
  (`sed -i` without suffix, `date -d`, `readlink -f`, `base64 -w`).
- **`pipefail`.** Never end a pipeline with a reader that exits early (`grep -q`,
  `head`, `awk '… exit'`); the writer gets SIGPIPE and the pipeline fails at random.
  Use `grep … >/dev/null`, `awk 'NR == 1'` or a `found` flag. Reading a file directly
  (`grep -q x file`) is fine.
- **No setting may start with `KC_`.** Keycloak reads those as its own configuration.
- **Settings and targets are checked.** A new key in `config/defaults.env` must appear in
  [configuration.md](docs/reference/configuration.md), a new make target (with a `## `
  comment) in [make-targets.md](docs/reference/make-targets.md); `make lint` fails
  otherwise.
- **State lives in `.kindcloak/`** and nowhere else in the repository.
- **`.yml` only for GitHub's files** – workflows and issue forms. Every other YAML file
  ends in `.yaml`.
- **Use the lab's kubeconfig.** Run `kubectl`, `helm` and similar tools with
  `KUBECONFIG=.kindcloak/kubeconfig`. The default context of the user's
  `~/.kube/config` belongs to another cluster.
- **Release vs. snapshot database.** A Keycloak built from `main` is `999.0.0-SNAPSHOT`
  and refuses a database created by a release (and the other way round). Switching
  between them needs `make reset` – see the destructive-command rule above.
- **`TESTARGS` is split at spaces, quotes are passed literally.**
  `TESTARGS="-run 'TestAcc…'"` runs no test and `go test` still reports `ok`. Use
  `TESTARGS="-run TestAccA|TestAccB"`.
- **Scenarios are self-contained.** A scenario never needs a change outside its
  directory; see [Write your own scenario](docs/how-to/write-a-scenario.md).

## Documentation

English (US spelling), structured according to [Diátaxis](https://diataxis.fr/): put
text on a tutorial, how-to, reference or explanation page, never mix kinds. Commands you
add or change in the documentation must have been run; walk through the tutorials before
a release. Update `CHANGELOG.md` under `[Unreleased]` with user-visible changes.

Text for GitHub itself – a pull request description, an issue, a comment, release
notes – has no line breaks inside a paragraph or a list item: GitHub shows every one of
them. Only the Markdown files of the repository stay wrapped; there GitHub joins the
lines. Release notes are the `CHANGELOG.md` section of the version with its lines joined.

## Git

Do not commit, push or create branches unless the user asks for it. Never commit
`.kindcloak/`, `config/local.env` or `config/values.local.yaml`.
