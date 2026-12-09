# How to switch between Keycloak versions

Use this to run a different release, to move between a release and a build from source,
to run the nightly build of `main`, or to test a database upgrade on purpose.

## Run a specific release

```bash
make kc-release KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.7.5
```

To make it the default for your lab, set it in `config/local.env`:

```ini
KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.7.5
```

`config/local.env` sets the default only. An image the lab remembers – one built from
source, or one named with `KEYCLOAK_IMAGE=…` on the command line as above – wins over it,
until you run `make kc-release` without an image:

```bash
make kc-release
```

Moving to a **newer** release on an existing database works like any Keycloak upgrade.
Moving to an **older** one does not; start from an empty database:

```bash
make reset
make kc-release KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.7.5
```

## Move between a release and a build from source

Builds from `main` identify as `999.0.0-SNAPSHOT`. Keycloak refuses to start such a
build on a database that a release created, and the other way round. kindcloak notices
this and stops with:

```text
warn The database was created by a different kind of Keycloak build (release vs. snapshot).
warn Start from an empty database:   make reset deploy
```

Usually an empty database is what you want:

```bash
make reset
make kc              # or: make kc-release
```

`make reset` deletes Keycloak, its database and the Terraform state stored in the
cluster. The cluster and everything scenarios installed stay.

## Run the nightly build of `main`

Keycloak publishes an image built from `main` every night. It runs unreleased code
without a source tree or a Maven build. Like a build from source it identifies as
`999.0.0-SNAPSHOT`, so it needs an empty database:

```bash
make reset
make kc-release KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:nightly
```

The lab remembers the image: later deploys keep running the nightly until
`make kc-release`. For the tags `nightly` and `latest` the cluster pulls the image every
time Keycloak starts, and `make deploy` restarts Keycloak once a day. A deploy on the
next day runs the newer nightly on the same database.

With an image overlay – files in `overlays/`, or the scenario `provider-acceptance` – the
cluster cannot pull the tag itself. `make deploy` then pulls it on every run and restarts
Keycloak when it has changed.

The nightly changes every day. When you report a problem, name the day, or reproduce it
with a build of a specific commit – see
[Build Keycloak from source and run it](build-keycloak-from-source.md).

Back to the release:

```bash
make reset
make kc-release
```

## Test the upgrade from a release to your build

Sometimes the upgrade is exactly what you want to test – for example when a pull request
contains a database migration. Create data with the release first, then allow the
migration explicitly:

```bash
make reset
make kc-release                 # 1. released version
make tf-apply                   # 2. some data
make kc-build kc-image          # 3. build your source tree
make deploy KEYCLOAK_EXTRA_ARGS="--spi-datastore-legacy-allow-migrate-existing-database-to-snapshot=true"
```

Keycloak migrates the database on start. `make logs` shows the migration; `make tf-plan`
shows whether the migrated data still matches your configuration.

There is no way back: after this the database belongs to the snapshot build.

## Check what is running

```bash
make info
```

## Related

- [Reset and clean up](reset-and-clean-up.md)
- [Build Keycloak from source and run it](build-keycloak-from-source.md)
