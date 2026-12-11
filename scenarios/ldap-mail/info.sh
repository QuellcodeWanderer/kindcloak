#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

cat <<EOF
  Mailpit         http://localhost:${MAILPIT_PORT}   (SMTP inside the cluster: mailpit:1025)
  OpenLDAP        ldap://localhost:${LDAP_PORT}   (inside the cluster: ldap://openldap:389)
                  bind cn=admin,dc=example,dc=org / admin, users gytha and magrat in ou=users,dc=example,dc=org
EOF
