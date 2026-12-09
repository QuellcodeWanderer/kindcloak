# How to use a custom host name

By default Keycloak answers on `http://localhost:8080` and derives its public URL from
each request. Use a fixed host name when you test behaviour that depends on it: issuer
URLs in tokens, cookies, redirects, or clients inside the cluster that must see the same
issuer as your browser.

The example uses `keycloak.kindcloak.test`. The `.test` top-level domain is reserved for
this purpose and never resolves on the internet.

## 1. Tell Keycloak its public URL

Create `config/values.local.yaml` (it is ignored by Git and applied to every deploy):

```yaml
hostname: http://keycloak.kindcloak.test:8080
```

```bash
make deploy
```

Keycloak now uses this URL as issuer and in every link it generates, whatever address
the request came in on. Backchannel endpoints (token, introspection, JWKS) still follow
the address of the request, so in-cluster clients can keep using the Service name.

## 2. Make the name resolve on your machine

Add this line to your hosts file:

```text
127.0.0.1 keycloak.kindcloak.test
```

| Platform | File | How |
|---|---|---|
| Linux | `/etc/hosts` | `sudo nano /etc/hosts` |
| macOS | `/etc/hosts` | `sudo nano /etc/hosts` |
| Windows, for the browser | `C:\Windows\System32\drivers\etc\hosts` | edit as administrator |
| Windows, inside WSL | `/etc/hosts` in the distribution | `sudo nano /etc/hosts`; WSL regenerates this file on start unless `generateHosts=false` is set in `/etc/wsl.conf` |

On Windows you need both entries: the browser runs on Windows, Terraform runs in WSL.

Check it:

```bash
curl -s http://keycloak.kindcloak.test:8080/realms/master/.well-known/openid-configuration
```

The `issuer` in the answer is `http://keycloak.kindcloak.test:8080/realms/master`.

## 3. Point Terraform at the name

```bash
make tf-plan KINDCLOAK_URL=http://keycloak.kindcloak.test:8080
```

or permanently in `config/local.env`:

```ini
KINDCLOAK_URL=http://keycloak.kindcloak.test:8080
```

## 4. Make the name resolve inside the cluster

Only needed when workloads in the cluster must reach Keycloak under the public name.
Add a rewrite rule to CoreDNS so that the name points at the Keycloak Service:

```bash
export KUBECONFIG=.kindcloak/kubeconfig
kubectl -n kube-system edit configmap coredns
```

Insert the `rewrite` line directly above the `kubernetes` line:

```text
    rewrite name keycloak.kindcloak.test keycloak.keycloak.svc.cluster.local
    kubernetes cluster.local in-addr.arpa ip6.arpa {
```

CoreDNS reloads its configuration within a minute. The Service listens on port 8080, so
`http://keycloak.kindcloak.test:8080` works from pods exactly as from your machine.

The rule lives in the cluster; after `make down` and `make up` you have to add it again.

## With TLS

With the [`tls` scenario](use-scenarios.md#keycloak-behind-a-tls-terminating-proxy-and-mutual-tls)
the certificate is issued for `localhost`. For another name, add it to `dnsNames` of the
certificate `keycloak-tls` in `scenarios/tls/manifests.yaml`, set
`hostname: https://keycloak.kindcloak.test:8443` and deploy again.

## Go back

Delete `config/values.local.yaml` (or the `hostname` line) and run `make deploy`.

## Related

- [Ports and URLs](../reference/ports-and-urls.md)
- [Platform differences](../explanation/platform-differences.md#names-and-addresses)
