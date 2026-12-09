# How to build Keycloak from source and run it

Use this when you want the cluster to run the Keycloak source tree on your disk – a
branch you are working on, or a pull request. To run `main` as it is, without a build,
use the nightly image – see
[Switch between Keycloak versions](switch-keycloak-version.md#run-the-nightly-build-of-main).

## Run your working copy

```bash
make kc
```

`make kc` runs three steps that you can also run one at a time:

| Step | Target | Result |
|---|---|---|
| Build the distribution with Maven | `make kc-build` | `quarkus/dist/target/keycloak-*.tar.gz` in the source tree |
| Build a container image from it | `make kc-image` | `kindcloak/keycloak:<branch>-<commit>` in your local image store |
| Load the image and roll it out | `make kc-deploy` | the Keycloak pod(s) run that image |

The cluster must exist (`make cluster` or `make up`). If the lab was running a released
version before, give it an empty database first – see
[Switch between Keycloak versions](switch-keycloak-version.md).

## Use a different source tree

The default is `../keycloak`. Point somewhere else for one command:

```bash
make kc KEYCLOAK_SRC=~/src/keycloak-feature-x
```

or permanently in `config/local.env`:

```ini
KEYCLOAK_SRC=/home/me/src/keycloak
```

## Run a pull request

```bash
make kc-pr PR=12345
```

This clones Keycloak once into `.kindcloak/src/keycloak` (a partial clone), checks the
pull request out there and runs `make kc` on it. Your own clone is not touched. Run the
same command again to pick up new commits of the pull request.

> [!WARNING]
> `.kindcloak/src/keycloak` belongs to kindcloak and is disposable: `make clean` deletes
> it, and the next `make kc-pr` refuses to switch while it has local changes. Do not build
> work of your own there.

To build on a pull request – review fixes, a follow-up change – fetch it into your own
clone and work there:

```bash
git -C ../keycloak fetch origin pull/12345/head
git -C ../keycloak switch --detach FETCH_HEAD
make kc
```

Create a branch in your clone before you commit. To try a small change quickly without
committing, you can also run `make kc-patch` on the pull request's tree; point it there
with `KEYCLOAK_SRC=.kindcloak/src/keycloak`, otherwise it stops with an error.

> [!CAUTION]
> Building a pull request executes its code and build scripts on your machine. Read the
> diff first; see [Security model](../explanation/security.md).

## Speed up or change the Maven build

Pass extra Maven arguments with `MVN_ARGS`:

```bash
make kc-build MVN_ARGS="-o"                                   # offline
make kc-build MVN_ARGS="-Dmaven.build.cache.enabled=true"     # Maven build cache
```

The base command is the one Keycloak documents for building the server:
`./mvnw -pl quarkus/deployment,quarkus/dist -am -DskipTests -DskipProtoLock=true install`.
kindcloak adds `-Dmaven.repo.local=.kindcloak/maven`, so the build's snapshot
artifacts stay out of `~/.m2`; see `MAVEN_REPO` in
[Configuration](../reference/configuration.md).

If your change touches only a few modules, you do not need to rebuild the whole
distribution: `make kc-patch` puts just those modules into the running image. See
[Iterate quickly on a Java change](iterate-on-a-keycloak-change.md).

## Build without the Maven set-up of your machine

Maven reads your `~/.m2/settings.xml`, and kindcloak lets it read `~/.m2/repository`
for what the lab's own repository does not hold. If either knows Keycloak artifacts of
the version `999.0.0-SNAPSHOT` from somewhere else – a company repository that publishes
them, or a fork you install with `mvn install` – a build can pick those up where it has
none of its own. Switch both off in `config/local.env`:

```ini
MAVEN_SETTINGS=config/maven-central-only.xml
MAVEN_REPO_FALLBACK=
```

The next build downloads every dependency once into `.kindcloak/maven`. If you reach
Maven Central only through a mirror, point `MAVEN_SETTINGS` at a settings file of your
own that names the mirror and nothing else.

One step of Keycloak's build, a check of the distribution's dependencies, starts Maven by
itself. It follows these settings only when the paths of the settings file and of the
repository contain no space.

## Go back to a released image

```bash
make reset          # releases cannot start on a database created by a build from main
make kc-release
```

`make kc-release KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.7.5` selects a specific
release.

## Check what is running

```bash
make info
```

The `Image` line shows the image the next deploy uses. To see the version Keycloak
reports, open the admin console: the page of the realm master, which the user menu in
the top right corner calls *Realm info*, has the tab *Server info*.

## Related

- [How source code reaches the cluster](../explanation/how-source-reaches-the-cluster.md)
- [Configuration reference](../reference/configuration.md)
