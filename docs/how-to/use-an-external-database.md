# How to run Keycloak on an external database

Use this to test Keycloak against a PostgreSQL you provide – a specific version, a
database with your own settings or data – instead of the one the lab starts.

## Point Keycloak at the database

The database must be reachable from the cluster, for example as a Service in the
Keycloak namespace or under a host name the cluster can resolve. Put its host into
`config/values.local.yaml`; the file is ignored by Git and passed to every deploy:

```yaml
database:
  mode: external
  external:
    host: ext-postgres
```

Then deploy and check:

```bash
make deploy
make smoke
```

Keycloak connects with database, user and password `keycloak` unless you set
`database.name`, `database.username` and `database.password` as well; see
[Chart values](../reference/chart-values.md). On an empty database Keycloak creates its
schema and the lab creates the admin user and the Terraform client, as on first start.

## Go back to the built-in database

Remove `config/values.local.yaml` and deploy again:

```bash
rm config/values.local.yaml
make deploy
```

The built-in database is stopped while the external one is in use, but its volume is
kept, so Keycloak finds its earlier data again.

## Related

- [Chart values](../reference/chart-values.md) – all `database.*` values.
- [Reset and clean up](reset-and-clean-up.md) – `make reset` deletes the volume of the
  built-in database, not the data of an external one.
