<!-- Thank you! Please keep one topic per pull request. See CONTRIBUTING.md. -->

## What does this change?

<!-- A short description. Link the issue it closes: "Closes #123". -->

## Why?

<!-- The problem it solves or the test case it makes possible. -->

## How was it tested?

<!-- The commands you ran and what you saw. "make lint" alone is not a test of a script change. -->

- Platform(s): <!-- Linux / macOS (Apple Silicon or Intel) / Windows (WSL2) -->
- Container engine:
- Scenarios exercised:

```text
make lint STRICT=1
make up SCENARIOS="…"
make smoke
```

## Checklist

- [ ] `make lint STRICT=1` passes.
- [ ] Every commit is signed off (see "Sign off your commits" in CONTRIBUTING.md).
- [ ] Scripts are compatible with bash 3.2 and use no GNU-only options.
- [ ] New or changed settings are in `config/defaults.env` and in `docs/reference/configuration.md`.
- [ ] New or changed make targets are in `docs/reference/make-targets.md`.
- [ ] Documentation is updated in the right Diátaxis category, with platform differences stated.
- [ ] `CHANGELOG.md` has an entry under *Unreleased*.
- [ ] A new scenario has a `smoke.sh` and a section in `docs/reference/scenarios.md`.
