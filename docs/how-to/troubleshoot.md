# How to troubleshoot

Start with these three commands; they answer most questions.

```bash
make doctor      # is the machine set up correctly?
make diagnose    # which pods are unhealthy, and what do they log?
make info        # what should be running, and where?
```

## The cluster does not start

**`cannot talk to docker - is the daemon running?`**
Start Docker Desktop, Colima or the Docker service. On Linux, check that your user is in
the `docker` group.

**`host port 8080 (http) is already in use`**
Another program uses the port. Either stop it, or pick another port in
`config/local.env` (for example `HTTP_PORT=18080`) and create the cluster again with
`make down && make up` (name your `SCENARIOS` again, `make down` forgets them). This
applies to the ports of scenarios you do not use as well,
such as 9090 (`PROMETHEUS_PORT`): the cluster publishes all of them, and `make doctor` and
`make up` stop when one is taken. See [Ports and URLs](../reference/ports-and-urls.md).

**Nodes never become ready (multi-node, Linux or WSL2)**
The inotify limits are too low. Raise them as described in
[Install on Linux](install-on-linux.md#4-raise-the-inotify-limits).

**The cluster was fine yesterday; now `kubectl` cannot connect**
The container engine was restarted. Run `make up`; it reconnects to the existing cluster
and waits for the API server.

## Keycloak does not become ready

`make deploy` stops as soon as the new pod has crashed three times, or cannot get its
image, and prints the pod's last log lines. Common causes:

**`Incorrect state of migration`**
The database was created by a release and you are starting a build from `main`, or the
other way round. See [Switch between Keycloak versions](switch-keycloak-version.md).

**`cannot log in as 'admin'` during bootstrap**
The lines above the message are what Keycloak's admin CLI answered. `Invalid user
credentials` means that the admin user has another password than the lab uses:
the admin user is created only when Keycloak starts on an empty database. If you changed
`ADMIN_USERNAME` or `ADMIN_PASSWORD` afterwards – or switched away from the
`provider-acceptance` scenario – run `make reset deploy`. After switching to that
scenario the message is `cannot log in as 'keycloak'`, and the remedy is the same.

**`ErrImageNeverPull`**
The pod asks for a locally built image that is not on the node, typically after the
cluster was re-created by hand. Run `make deploy`; it loads the image again.

**`ImagePullBackOff`**
The cluster cannot pull the image, usually because its name or tag is wrong. `make info`
shows the image; `make kc-release` goes back to the default.

**The pod is `Pending`**
The machine or the container engine's VM is out of memory or CPU. Check with
`make status`; give the engine more memory (see the install guide for your platform) or
switch scenarios off.

**It simply takes a long time**
The first start of a new image re-augments Keycloak for PostgreSQL; allow a minute.
The wait time is `ROLLOUT_TIMEOUT` (seconds).

## Builds fail

**Maven: `Invalid log category format` or other odd configuration errors**
Keycloak's build reads every `KC_*` environment variable as Keycloak configuration.
Unset such variables in your shell before `make kc-build`.

**Maven: unsupported class file version / wrong JDK**
Use JDK 17, 21 or 25. `make doctor` shows which JDK is on your `PATH`.

**The Keycloak source tree is modified after a build**
kindcloak builds with an English locale because some generated files contain localized
text. If you build Keycloak yourself with another locale, files such as
`js/libs/keycloak-admin-client/openapi.json` change. Restore them with `git restore`.

**`go: go.mod requires go >= …`**
Your Go is older than the provider needs. Update Go or use `PROVIDER_BUILD=docker`.

**`kc-patch needs an image built from source first`**
`make kc-patch` layers JARs on an image that `make kc` built. Run `make kc` once.

**`the current image was built from …, not from …`**
`make kc-patch` would mix JARs of two source trees; such a server starts, but fails
later, for example with `401` on the admin API. Pass the tree named in the message as
`KEYCLOAK_SRC`, or run `make kc` for the tree you want.

## Terraform fails

**`no local provider build found`**
Run `make provider-build` before using `PROVIDER=local`.

**`401 Unauthorized` or `invalid_client`**
The Terraform client does not exist in this Keycloak, usually after a manual database
change. `make deploy` creates it again.

**Terraform wants to create resources that already exist, or cannot find ones it knows**
State and Keycloak are out of step – typically after the database or the Terraform state
was changed or removed on its own, for example by hand. `make reset` always clears both. To start over: `make reset deploy tf-apply`.

**`x509: certificate signed by unknown authority`**
You are using an `https://` URL. With the `tls` scenario the lab CA is passed to the
provider automatically; for your own configuration copy the `root_ca_certificate` line
from `terraform/base/providers.tf` and the variable `root_ca_certificate_file` from
`terraform/base/variables.tf`. The make targets set the variable.

**Errors from Keycloak under parallel writes (HTTP 500, optimistic locking)**
Some Keycloak operations do not like concurrency. Reproduce with the default, then try
`make tf-apply TF_PARALLELISM=1` to see whether that is the cause.

## The browser


**The browser does not trust `https://localhost:8443`**
Import `.kindcloak/tls/ca.crt` as a certificate authority, or use `curl --cacert`.

## Still stuck

Collect the evidence and open an issue:

```bash
make doctor   > report.txt 2>&1   # creates the file
make info    >> report.txt 2>&1   # appends
make diagnose >> report.txt 2>&1
```

Before you post it, replace the admin password in the line `Admin console` of
`report.txt`: `make info` prints the generated password from
`.kindcloak/credentials.env` there. The other credentials it shows (Grafana, OpenLDAP,
the scenario `provider-acceptance`) are fixed lab values and already public. Paths in the
report contain your home directory.

## Related

- [Make targets](../reference/make-targets.md)
- [Ports and URLs](../reference/ports-and-urls.md)
- [Reset and clean up](reset-and-clean-up.md)
