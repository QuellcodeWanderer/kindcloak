# Security policy

## Scope

kindcloak is a local test lab. It is **insecure by design** in the ways described in
[Security model](docs/explanation/security.md): plain HTTP, known credentials, an
all-powerful Terraform client, development settings. These are not vulnerabilities and
do not need a private report.

What does count as a vulnerability in kindcloak:

- the lab becoming reachable from outside the machine with default settings;
- scripts acting on something outside the lab – another cluster, another kubeconfig,
  files outside the checkout and the source trees you configured;
- scripts executing code from a source the user did not choose;
- credentials of the user (not of the lab) being written to disk, logged or sent
  anywhere;
- a pinned dependency in `config/defaults.env` that is known to be malicious.

Vulnerabilities in Keycloak or in terraform-provider-keycloak are not in scope here.
Report those to the respective projects:
[Keycloak security](https://github.com/keycloak/keycloak/security/policy),
[provider repository](https://github.com/keycloak/terraform-provider-keycloak/security).

## Reporting a vulnerability

Please do **not** open a public issue.

Use GitHub's private vulnerability reporting: open the **Security** tab of this
repository and choose **Report a vulnerability**. Include

- what you observed and what you expected,
- the steps to reproduce it (commands, platform, versions from `make doctor`),
- the impact you see.

You can expect an acknowledgement within a week. Fixes are released as soon as they are
ready; you will be credited unless you prefer otherwise.

## Supported versions

Only the latest release and the `main` branch receive fixes.
