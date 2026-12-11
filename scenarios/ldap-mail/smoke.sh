#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
# ldap-mail: Mailpit and OpenLDAP run and are reachable, and the directory holds the
# users that the example realm federates.

curl -fsS -m 10 "http://localhost:${MAILPIT_PORT}/api/v1/info" >/dev/null ||
  die "Mailpit does not answer on port $MAILPIT_PORT"
ok "Mailpit answers on port $MAILPIT_PORT"
# Ask the directory itself: a host port can accept connections while the pod is down.
k -n "$NAMESPACE" exec deployment/openldap -- ldapsearch -x -H ldap://localhost:1389 \
  -D cn=admin,dc=example,dc=org -w admin -b ou=users,dc=example,dc=org '(uid=gytha)' dn 2>/dev/null |
  grep '^dn:' >/dev/null || die "OpenLDAP does not return the seeded user 'gytha'"
ok "OpenLDAP serves the seeded users"
