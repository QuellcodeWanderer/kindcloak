# How to reset and clean up

Pick the smallest hammer that does the job.

| I want to … | Command | Removes | Keeps |
|---|---|---|---|
| apply changed settings or a new image | `make deploy` | nothing | everything |
| restart Keycloak as it is | `kubectl rollout restart`, see below | nothing | everything |
| start with an empty Keycloak | `make reset`, then `make deploy` | Keycloak, its database, Terraform state in the cluster | cluster, scenario add-ons, built images, credentials |
| also remove scenario add-ons | `make undeploy` | the above, plus what the active scenarios installed, their namespaces and the scenario selection | cluster, built images, credentials, the CRDs of the add-ons |
| free the machine | `make down` | the whole cluster | built images, local provider build, credentials |
| forget everything | `make clean` | the cluster and `.kindcloak/` | your configuration in `config/` |

## Restart Keycloak

`make deploy` restarts Keycloak only when a setting or the image changed. To restart it
as it is:

```bash
export KUBECONFIG=.kindcloak/kubeconfig
kubectl -n keycloak rollout restart deployment/keycloak
kubectl -n keycloak rollout status deployment/keycloak
```

## Start with an empty Keycloak

```bash
make reset
make deploy
```

Use this after switching between a release and a build from source, after changing the
admin credentials, or when Terraform state and Keycloak have drifted apart.

## Remove only what Terraform created

```bash
make tf-destroy
make tf-destroy TF_DIR=scenarios/ldap-mail/terraform
```

## Stop for the day

```bash
make down
```

Tomorrow `make up` gives you a fresh lab. The image you built from source is still in
your local image store, so `make up` does not rebuild anything. The scenarios are not
remembered: start with `make up SCENARIOS="…"` if you used some.

To keep the cluster and only pause it, stop your container engine; `make up` reconnects
to the existing cluster afterwards.

## Free disk space

Images built from source add up. List and remove them:

```bash
docker image ls 'kindcloak/*'
docker image rm $(docker image ls -q 'kindcloak/*')
```

Remove kindcloak's own clones of pull requests, build contexts and caches:

```bash
make clean
```

> [!WARNING]
> `make clean` deletes everything below `.kindcloak/` without asking – including the
> clones of pull requests in `.kindcloak/src/`. Keep your own work in your own clones
> (`KEYCLOAK_SRC`, `PROVIDER_SRC`), never in `.kindcloak/`.

`make clean` also deletes the generated admin password and client secret; the next
`make up` generates new ones. It deletes kindcloak's Maven repository
`.kindcloak/maven` as well, so the next Keycloak build downloads what is not in `~/.m2`.

Maven and Go keep their own caches in your home directory (`~/.m2`, the Go build cache);
kindcloak reads them but installs nothing into `~/.m2`. Maven and Quarkus still update
metadata and index files there.

## Related

- [Make targets](../reference/make-targets.md)
- [Switch between Keycloak versions](switch-keycloak-version.md)
