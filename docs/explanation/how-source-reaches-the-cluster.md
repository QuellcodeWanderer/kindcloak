# How source code reaches the cluster

The purpose of the lab is to run code that is not released yet. This page follows a
change from your editor to the place where it executes, for both projects, and explains
why each step is the way it is.

## Keycloak

A change in the Keycloak source tree runs **in a pod**. To get there it has to become a
distribution, then an image, then be present on the cluster nodes.

```text
 source tree ──(1) Maven──▶ distribution ──(2) docker build──▶ image in local store
                                                                     │
                 pod runs it ◀──(4) helm upgrade── image on nodes ◀──(3) load
```

### 1. Source → distribution

`make kc-build` runs the Maven command that Keycloak documents for building the server.
It produces `quarkus/dist/target/keycloak-<version>.tar.gz`, the same archive a release
publishes.

The build runs **in your source tree, with your JDK**, using the tree's own Maven
wrapper. Nothing is copied first, so incremental builds are as fast as Maven allows and
your IDE sees the same `target/` directories. kindcloak adds two things:

- It forces an English locale for the JVM, because a few files that the build
  regenerates contain localized text and would otherwise show up as modifications in Git.
- It installs into its own Maven repository, `.kindcloak/maven` (`MAVEN_REPO`). Every
  Keycloak build installs its modules as `999.0.0-SNAPSHOT`; in `~/.m2` they would
  replace the artifacts of the same version that other projects on your machine use,
  for example snapshots from a company repository, with the JARs of whatever pull
  request you built last. `~/.m2/repository` is still read as a fallback, so
  dependencies you already have are not downloaded again.

Keycloak's build starts Maven a second time by itself, for a check of the distribution's
dependencies. That Maven gets the same repository and settings through the environment
variable `MAVEN_ARGS`, unless one of the paths contains a space.

The separation works in one direction only. Maven still reads `~/.m2/settings.xml` and
the fallback repository, and where the lab's repository has no artifact of its own, a
`999.0.0-SNAPSHOT` from there is used. A full build makes every module it needs itself,
so this matters for `make kc-patch`, which builds single modules. `MAVEN_SETTINGS` and
`MAVEN_REPO_FALLBACK` close that direction as well; see
[Build without the Maven setup of your machine](../how-to/build-keycloak-from-source.md#build-without-the-maven-setup-of-your-machine).

### 2. Distribution → image

`make kc-image` copies the archive into an empty build context together with
`quarkus/container/Dockerfile` **from the same source tree** and builds it.

Using the tree's own Dockerfile matters: a pull request that changes how the image is
assembled is tested with that change, and the image is structured exactly like the
official one.

The image is tagged `kindcloak/keycloak:<branch>-<commit>`. A tree with uncommitted
changes gets `-dirty-<timestamp>` appended. The tag answers the question you will have
an hour later: *which code is this pod running?*

### 3. Image → cluster nodes

The cluster nodes are containers with their own container runtime and image store. An
image in your Docker image store is invisible to them. `make kc-deploy` therefore copies
the image into every node (`kind load`, with a direct import as fallback for Docker
installations where that fails).

The alternative would be a registry inside or beside the cluster. Loading directly was
chosen because it has no moving parts: no registry to run, no TLS or insecure-registry
configuration that differs per platform.

Images built by kindcloak are deployed with `imagePullPolicy: Never`. If such an image
is missing on a node, the pod fails visibly instead of silently pulling something else.

### 4. Nodes → pod

The chart is upgraded with the new image reference. Because the tag changes with every
commit, Kubernetes sees a new pod template and rolls the Deployment. For the case where
the tag stays the same but the content changed – rebuilding the same commit – the image
id is written into a pod annotation, which forces the rollout as well.

### The short cut: patching

A full distribution build is the price of correctness, not a necessity for every edit.
The distribution contains each Keycloak module as a JAR in `lib/lib/main/`.
`make kc-patch` rebuilds only the modules you name and layers their JARs over the same
files of the current image.

This works because of how the lab starts Keycloak. The pod runs `start` without
`--optimized`, so Keycloak re-runs its build step at startup and processes whatever
JARs are present. A swapped JAR is not a hack around a pre-built server; it is input to
a build that happens anyway.

The limits follow from the mechanism. Only the JARs you rebuilt change, so a module
whose callers needed recompiling, or anything assembled during the distribution build
(the Quarkus extension, the JavaScript consoles), needs the full `make kc`.

### Overlays

Provider JARs and themes of your own are not part of Keycloak's source tree. They are
added as one more image layer on top of whatever Keycloak image is current – released,
built or patched. The overlay image is named after a hash of its inputs, so it is
rebuilt exactly when the base image or the overlay files change.

## The provider

A change in terraform-provider-keycloak runs **on your machine**, in a process that
Terraform starts. Nothing needs to enter the cluster.

```text
 source tree ──(1) go build──▶ .kindcloak/provider/terraform-provider-keycloak
                                        ▲
 terraform ──(2) dev_overrides──────────┘ ──(3) Admin REST API──▶ Keycloak in the cluster
```

### 1. Source → binary

`make provider-build` compiles the tree into `.kindcloak/provider/`. The binary is not
installed into Terraform's plugin directories and no version number is invented for it.

### 2. Making Terraform use it

Terraform normally downloads providers from a registry and verifies them against a lock
file. For development it offers `dev_overrides`: a CLI configuration entry that maps a
provider address to a local directory. kindcloak writes such a configuration into
`.kindcloak/dev.tfrc` and, when you pass `PROVIDER=local`, points Terraform at it
through `TF_CLI_CONFIG_FILE` for that one command.

This has three useful consequences:

- **The configuration under test is unchanged.** The `.tf` files keep saying
  `source = "keycloak/keycloak"`. What you test is what users will run.
- **Switching is free.** Release and local build are one variable apart, so comparing
  them – the most common question when reviewing a provider change – is two commands.
- **It is explicit.** Terraform prints a warning whenever an override is active, and
  your global Terraform configuration is never edited.

Pinned releases (`PROVIDER_VERSION`) use the opposite mechanism: a generated
[override file](https://developer.hashicorp.com/terraform/language/files/override) that
tightens the version constraint, so that Terraform downloads exactly that release.

### 3. Reaching Keycloak

The provider talks to `http://localhost:8080`. From its point of view the cluster is
just a Keycloak. That is the point: provider behavior is tested against a Keycloak
that is deployed the way real installations deploy it, including – with scenarios – a proxy in
front of it, several nodes behind it, or an LDAP server beside it.

## Pull requests

`make kc-pr` and `make provider-pr` add a step zero: getting the source. Pull requests
are fetched into clones that belong to kindcloak, under `.kindcloak/src/`. Your own
clones are never used for this, so testing somebody's pull request cannot disturb your
branches, your stashes or your IDE.

From there the path is the one described above, with `KEYCLOAK_SRC` or `PROVIDER_SRC`
pointing at that clone.

Fetching a pull request is fetching **code that will run on your machine**: Maven
plugins, build scripts, Go code, tests. The implications are in the
[Security model](security.md#building-other-peoples-code).

## Both at once

The two paths are independent, so they combine: a provider built from a pull request
can be run against a Keycloak built from another pull request, in a cluster with three
replicas behind a TLS proxy. Each of those is one variable or one scenario.

## Related

- [Build Keycloak from source and run it](../how-to/build-keycloak-from-source.md)
- [Use a locally built provider](../how-to/use-a-local-provider-build.md)
- [Architecture](architecture.md)
