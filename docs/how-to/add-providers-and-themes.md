# How to add custom providers and themes

Use this to run your own Keycloak extensions (SPI implementations, themes) in the lab,
on a released image or on one built from source.

## Add a provider JAR

1. Copy the JAR into `overlays/providers/`:

   ```bash
   cp ~/src/my-extension/target/my-extension.jar overlays/providers/
   ```

2. Deploy:

   ```bash
   make deploy
   ```

kindcloak builds a small image on top of the current Keycloak image with your JAR in
`/opt/keycloak/providers/` and rolls it out. Keycloak registers the providers at start.

## Add a theme

Copy the theme directory into `overlays/themes/` and deploy:

```bash
cp -R ~/src/my-theme overlays/themes/my-theme
make deploy
```

The theme ends up in `/opt/keycloak/themes/my-theme` and can be selected in the realm
settings.

## Add other files

Files in `overlays/data/` are copied to `/opt/keycloak/data/` – for example a keystore
that a realm key provider should read.

## Update or remove an overlay

Replace or delete the files and run `make deploy` again. The overlay image is rebuilt
whenever the files or the underlying Keycloak image change; when `overlays/` is empty
the plain Keycloak image is used.

## Check that it worked

```bash
make info        # the Image line still names the underlying Keycloak image
KUBECONFIG=.kindcloak/kubeconfig kubectl -n keycloak get deployment keycloak -o wide
```

The `IMAGES` column of the second command shows `kindcloak/keycloak-overlay:<hash>`.

In the admin console, the page of the realm master (user menu, top right: *Realm info*)
has the tab *Provider info*, which lists your provider.

## Notes

- Everything in `overlays/` except `.gitkeep` is ignored by Git.
- A provider compiled against one Keycloak version may not load in another. If the
  pod crashes after you have added a JAR, `make diagnose` shows the reason.
- Scenarios can contribute overlay files as well; see
  [Write your own scenario](write-a-scenario.md).

## Related

- [Write your own scenario](write-a-scenario.md)
- [Repository layout](../reference/repository-layout.md) – the `overlays/` directories.
