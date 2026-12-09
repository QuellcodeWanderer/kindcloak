# Tutorial: test a Keycloak change

In this tutorial you build Keycloak from source, run that build in the cluster, change a
line of Keycloak and see the change in your browser half a minute later. This is the
loop you use while you work on a change of your own, before it becomes a pull request.
At the end you run somebody else's pull request the same way.

Plan for 20–40 minutes. Nearly all of it is the first Maven build; later builds are much
faster.

## Before you begin

- You have completed [Your first lab](01-first-lab.md).
- You have a clone of Keycloak next to your kindcloak checkout, at `../keycloak`:

  ```bash
  git clone https://github.com/keycloak/keycloak.git ../keycloak
  ```

  Your clone can live anywhere; point `KEYCLOAK_SRC` at it (see
  [Configuration](../reference/configuration.md)).

- You have JDK 17, 21 or 25 on your `PATH` (`make doctor` tells you).

## 1. Start with an empty cluster

A Keycloak built from `main` refuses to start on a database that a released version
created. Start clean, and create only the cluster this time:

```bash
make down
make cluster
```

The last line starts with `ok cluster 'kindcloak' is ready`.

## 2. Build Keycloak and run it

```bash
make kc
```

Three things happen, one after the other:

1. **Build** – Maven builds the server distribution in `../keycloak`. The first run
   downloads dependencies and builds the admin console; get a coffee.
2. **Image** – the distribution is packed into a container image with the `Dockerfile`
   from that same source tree. The image is named after the branch and commit, for
   example `kindcloak/keycloak:main-bec5218c32`.
3. **Deploy** – the image is copied into the cluster and rolled out.

It ends with the familiar summary. This time the `Image` line shows your build:

```text
  Image           kindcloak/keycloak:main-bec5218c32
```

## 3. Confirm what is running

Sign in to <http://localhost:8080/admin> (`make info` shows the password). The console
opens on the page of the realm **master**; select its tab **Server info**. The version
reads `999.0.0-SNAPSHOT` – that is what Keycloak calls every build from `main`.

## 4. Change Keycloak

Now make a change you can see. Open this file in your Keycloak clone:

```text
../keycloak/themes/src/main/resources/theme/base/login/messages/messages_en.properties
```

Find the line that starts with `loginAccountTitle=` and change it to:

```properties
loginAccountTitle=Sign in to the kindcloak lab
```

## 5. Get the change into the cluster – the fast way

You changed one module, `themes`. You do not need to rebuild everything:

```bash
make kc-patch MODULES=themes
```

This rebuilds only that module, puts its JAR on top of the image you built in step 2 and
rolls the result out. It takes well under a minute.

Open a private browser window and go to <http://localhost:8080/admin>. The login page
now says **Sign in to the kindcloak lab**.

You have just run your own change to Keycloak in a Kubernetes cluster.

## 6. Do the same with somebody else's pull request

For a pull request you do not have checked out, one command fetches it into a separate
clone inside `.kindcloak/`, builds it and deploys it. Your own clone in `../keycloak` is
not touched. Replace the number with a real pull request:

```bash
make kc-pr PR=12345
```

> [!CAUTION]
> Building a pull request runs its code and its build scripts on your machine. Read the
> diff first. See [Security model](../explanation/security.md).

## 7. Clean up

Undo the edit in your Keycloak clone:

```bash
git -C ../keycloak restore themes/src/main/resources/theme/base/login/messages/messages_en.properties
```

Go back to the released image, on a fresh database:

```bash
make reset
make kc-release
```

## What you have learned

- `make kc` is build + image + deploy for the source tree in `KEYCLOAK_SRC`.
- `make kc-patch MODULES=…` is the fast inner loop for changes in single modules.
- `make kc-pr PR=…` does the same for a pull request without touching your clone.
- Builds from `main` and released versions do not share a database; `make reset` gives
  you an empty one.

## Where to go next

- [Build Keycloak from source and run it](../how-to/build-keycloak-from-source.md) – all the options.
- [Iterate quickly on a Java change](../how-to/iterate-on-a-keycloak-change.md) – what `kc-patch` can and cannot do.
- [Debug Keycloak with your IDE](../how-to/debug-keycloak.md)
- [How source code reaches the cluster](../explanation/how-source-reaches-the-cluster.md)
