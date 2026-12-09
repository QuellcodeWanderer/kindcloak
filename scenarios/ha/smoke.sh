#!/usr/bin/env bash
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/common.sh"
# ha: all Keycloak replicas and all PostgreSQL instances are ready, and the replicas
# form one cluster instead of running side by side.

wanted="$(k -n "$NAMESPACE" get deployment "$RELEASE" -o jsonpath='{.spec.replicas}')"
ready="$(k -n "$NAMESPACE" get deployment "$RELEASE" -o jsonpath='{.status.readyReplicas}')"
[ "${ready:-0}" = "$wanted" ] || die "only ${ready:-0} of $wanted Keycloak replicas are ready"
ok "$ready Keycloak replicas are ready"

# A failover test right after deploy breaks the database while replicas still join.
db_wanted="$(k -n "$NAMESPACE" get cluster.postgresql.cnpg.io "$RELEASE-db" -o jsonpath='{.spec.instances}')"
instances="$(k -n "$NAMESPACE" get cluster.postgresql.cnpg.io "$RELEASE-db" -o jsonpath='{.status.readyInstances}')"
[ "${instances:-0}" -ge 1 ] || die "the PostgreSQL cluster has no ready instance"
[ "$instances" = "$db_wanted" ] ||
  die "only $instances of $db_wanted PostgreSQL instances are ready; replicas may still be joining"
ok "PostgreSQL cluster has $instances of $db_wanted instances ready"

# Every node must see all others, otherwise sessions would not be shared.
pod="$(keycloak_pod)"
# The last view the pod logged: ISPN000094 for a new view, ISPN000093 for one merged after
# a split (a laptop that slept). The size follows the view id, "[<node>|<n>] (3) [...";
# a merged view lists its parts after that, and node names contain brackets of their own.
members="$(k -n "$NAMESPACE" logs "$pod" -c keycloak |
  sed -n 's/.*ISPN00009[34]: Received new[^]]*] (\([0-9][0-9]*\)) .*/\1/p' | tail -1 || true)"
[ -n "$members" ] ||
  die "pod $pod has no cluster view in its log - the test reads it there and needs the log level info (KEYCLOAK_LOG_LEVEL)"
[ "$members" = "$wanted" ] ||
  die "pod $pod last reported a cluster view with $members member(s), expected $wanted - the replicas do not form one cluster"
ok "Keycloak cluster view has $members members"
