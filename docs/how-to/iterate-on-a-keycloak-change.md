# How to iterate quickly on a Java change

A full `make kc` rebuilds the whole distribution. When your change is confined to one or
a few Maven modules, `make kc-patch` gets it into the cluster in well under a minute.

## Prerequisite

The cluster runs an image built from the same source tree (`make kc` has run once).
`make kc-patch` checks this and stops when the image comes from another tree – for
example after `make kc-pr`, whose tree is `.kindcloak/src/keycloak` (fine for a quick
experiment; that tree is disposable, so keep real work in your own clone):

```bash
make kc-patch MODULES=services KEYCLOAK_SRC=.kindcloak/src/keycloak
```

## Patch one module

```bash
make kc-patch MODULES=services
```

`MODULES` takes the module **directories** relative to the root of the Keycloak source
tree. Several modules are separated by spaces:

```bash
make kc-patch MODULES="services server-spi-private model/jpa"
```

What happens:

1. Maven runs `package` for exactly these modules (`-pl`, without `-am`).
2. Their JARs are copied over the same-named JARs of the current image, in
   `/opt/keycloak/lib/lib/main/`. The result is a new image tagged
   `…-patch-<timestamp>`.
3. That image is loaded into the cluster and rolled out.

Patches accumulate: the next `make kc-patch` builds on the patched image.

## Find the module for a file

The module is the nearest directory with a `pom.xml` above the file you edited:

| You edited | `MODULES` |
|---|---|
| `services/src/main/java/…` | `services` |
| `server-spi-private/src/…` | `server-spi-private` |
| `model/jpa/src/…` | `model/jpa` |
| `themes/src/main/resources/theme/…` | `themes` |
| `quarkus/runtime/src/…` | use `make kc` (see below) |

## Know when to use `make kc` instead

Run the full build when

- you changed a module that others depend on **and** changed its API – dependants need
  recompiling too (either list them all in `MODULES` or run `make kc`);
- you changed anything under `quarkus/` (the Quarkus extension is assembled during the
  distribution build), `js/` (admin and account console), or a `pom.xml`;
- you switched branches or pulled new commits;
- something behaves strangely after a patch. `make kc` always gives you a clean image.

## Related

- [Build Keycloak from source and run it](build-keycloak-from-source.md)
- [How source code reaches the cluster](../explanation/how-source-reaches-the-cluster.md) explains why a swapped JAR is picked up.
