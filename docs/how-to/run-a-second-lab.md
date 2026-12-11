# How to run a second lab next to the first

Use this to compare two Keycloak versions side by side, or to try something without
touching the lab you work with.

## Start it

A second lab needs three things of its own: a cluster name, a state directory and host
ports. Set them in the environment of the shell you use for the second lab:

```bash
export KINDCLOAK_STATE="$PWD/.kindcloak/second" CLUSTER_NAME=kc2
export HTTP_PORT=28080 HTTPS_PORT=28443 MTLS_PORT=29443 MGMT_PORT=29000 KEYCLOAK_DEBUG_PORT=25005
export MAILPIT_PORT=28025 LDAP_PORT=23890 GRAFANA_PORT=23000 PROMETHEUS_PORT=29091 JAEGER_PORT=26687
make up
make smoke
```

The second Keycloak answers on <http://localhost:28080>; `make info` shows its admin
password, which is generated separately.

All three are needed:

- **Cluster name** – a lab only works with the cluster it created itself. Under the name
  of the first cluster `make up` stops, because that cluster belongs to the first lab.
- **State directory** – `.kindcloak/` holds the kubeconfig, the admin password, the
  remembered scenarios and image, the Terraform working files and the note which cluster
  is the lab's. Without a directory of its own the second lab would overwrite them; the
  first lab would then no longer recognize its cluster, and `make down` of the second
  would delete the kubeconfig and the Terraform files of the first.
- **Host ports** – every cluster publishes all ten ports, including those of scenarios
  you do not use. `make up` stops when one is taken.

`KINDCLOAK_STATE` is read from the environment only; in `config/local.env`, which both
labs share, it is an error. Name a directory that does not exist yet or is empty: a
directory with other content is refused, because `make down` and `make clean` delete in
it.

The two labs share the checkout, and with it the Terraform configurations. Terraform
keeps its lock file, and kindcloak the version pinned with `PROVIDER_VERSION`, next to a
configuration. Labs that use different provider versions therefore initialize Terraform
again whenever you switch from one to the other; nothing is lost by that.

## In a second checkout

A second checkout or Git worktree of kindcloak has a state directory of its own already.
It still needs another cluster name and other host ports – put them into its
`config/local.env`. With the default name its `make up` stops as long as the cluster of
the first checkout exists.

## Remove it

In the shell with the exports:

```bash
make down
```

This deletes the cluster `kc2`; the first lab is not touched. `.kindcloak/second` keeps
the admin password for the next `make up`. When you no longer need it:

```bash
rm -rf .kindcloak/second
```

Remove the second lab before you run `make clean` in the first one – `make clean`
deletes all of `.kindcloak/`, including `.kindcloak/second`, but not the cluster `kc2`.

## Related

- [Ports and URLs](../reference/ports-and-urls.md)
- [Configuration](../reference/configuration.md)
- [Reset and clean up](reset-and-clean-up.md)
