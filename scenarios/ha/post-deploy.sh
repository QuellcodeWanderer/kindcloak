#!/usr/bin/env bash
# ha: Keycloak is ready as soon as the PostgreSQL primary runs; the replicas join later.
# Wait for all of them, so that a failover right after 'make up' has a replica to promote.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"

info "Waiting for all PostgreSQL instances"
k -n "$NAMESPACE" wait --for=condition=Ready "cluster.postgresql.cnpg.io/$RELEASE-db" --timeout=600s >/dev/null ||
  die "the PostgreSQL cluster '$RELEASE-db' did not become ready (see 'make diagnose')"
ok "PostgreSQL cluster '$RELEASE-db' is ready"
