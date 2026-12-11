# How to enable and combine scenarios

Scenarios add building blocks to the lab: more replicas, a directory server, TLS,
monitoring. Use them to reproduce a problem that only shows up in a richer setup.

## Enable scenarios

Name them when you start or deploy:

```bash
make up SCENARIOS="tls observability"
```

The selection is remembered. Later commands – `make deploy`, `make kc`, `make smoke` –
use the same scenarios until you name a different set. `make down` and `make undeploy`
forget it: name the scenarios again when you start the lab the next time.

`make info` lists the active scenarios and the URLs they add.

![Terminal recording: make up with the scenarios tls and observability, then make smoke with the checks each scenario adds](../../.github/assets/demo-scenarios.gif)

## Change the selection

Name the new set. To switch all scenarios off:

```bash
make deploy SCENARIOS=none
```

Switching a scenario off stops Keycloak from using it, but leaves what the scenario
installed (operators, OpenLDAP, Grafana …) in the cluster. No command removes the add-ons
alone: `make undeploy` first removes Keycloak with its database and the Terraform state,
as `make reset` does, and then what the scenarios installed. The cluster stays. Run it
while the scenarios are still active:

```bash
make undeploy
```

For scenarios that you have already switched off, name them. Keycloak and its database
are removed here as well; of the add-ons only those of the named scenarios go:

```bash
make undeploy SCENARIOS="tls observability"
```

`make undeploy` also forgets the selection; the next `make deploy` starts without
scenarios unless you name some. Name those again whose add-ons you kept.

## Know when a reset or a new cluster is needed

| Change | What to do |
|---|---|
| add or remove `ldap-mail`, `tls`, `mtls`, `observability` | just `make deploy SCENARIOS="…"` |
| add or remove `ha` | `make down`, then `make up SCENARIOS="…"` – worker nodes can only be created with the cluster, and the database changes |
| add or remove `provider-acceptance` | `make reset`, then `make up SCENARIOS="…"` – it uses different admin credentials |

## Recipes

### Three clustered replicas on a replicated database

```bash
make down
make up SCENARIOS=ha
make smoke
```

`make smoke` confirms that three replicas and three database instances are ready and
that every node sees a cluster of three. Try a failover:

```bash
export KUBECONFIG=.kindcloak/kubeconfig
kubectl -n keycloak delete pod keycloak-db-1          # the PostgreSQL primary
kubectl -n keycloak get cluster.postgresql.cnpg.io -w
```

### LDAP federation and outgoing mail

```bash
make up SCENARIOS=ldap-mail
make tf-apply TF_DIR=scenarios/ldap-mail/terraform
```

The example creates the realm `ldap-mail`, federated with the lab's OpenLDAP (users
`gytha` and `magrat`, password equal to the user name) and sending mail to Mailpit. The
users from OpenLDAP have no email address; the local user `esme` (password `esme`) has
one. To see an email, open <http://localhost:8080/realms/ldap-mail/account>, choose
*Forgot Password?*, enter `esme` and read the mail in Mailpit at
<http://localhost:8025>.

### Keycloak behind a TLS-terminating proxy, and mutual TLS

```bash
make up SCENARIOS=tls
make smoke
```

- <https://localhost:8443> – TLS ends at the ingress controller; Keycloak sees
  `X-Forwarded-*` headers.
- <https://localhost:9443> – TLS ends at Keycloak, which asks for a client certificate.

The lab CA and a client certificate are written to `.kindcloak/tls/`:

```bash
curl --cacert .kindcloak/tls/ca.crt https://localhost:8443/realms/master
curl --cacert .kindcloak/tls/ca.crt \
     --cert .kindcloak/tls/client.crt --key .kindcloak/tls/client.key \
     https://localhost:9443/realms/master
```

Run Terraform through the proxy; the CA is passed to the provider automatically:

```bash
make tf-plan KINDCLOAK_URL=https://localhost:8443
```

To make your browser trust the lab, import `.kindcloak/tls/ca.crt` as a certificate
authority – and remove it again when you are done.

### Mutual TLS that is enforced

With `tls`, Keycloak asks for a client certificate but also serves requests without one.
To require it, use the scenario `mtls` instead – the two exclude each other:

```bash
make deploy SCENARIOS=mtls
curl --cacert .kindcloak/tls/ca.crt https://localhost:9443/realms/master
```

The `curl` without `--cert` and `--key` now fails during the TLS handshake; with them it
answers as before. Plain HTTP on port 8080 is not affected.

### Metrics, dashboards and traces

```bash
make up SCENARIOS=observability
```

- Grafana <http://localhost:3000> (admin / admin) – folder *Keycloak* contains the
  dashboards maintained by the Keycloak project.
- Prometheus <http://localhost:9090>
- Jaeger <http://localhost:16686> – select the service `keycloak`.

Generate some load, for example with `make tf-apply`, and watch the graphs.

## Related

- [Scenario reference](../reference/scenarios.md) – exactly what each scenario installs and sets.
- [Write your own scenario](write-a-scenario.md)
