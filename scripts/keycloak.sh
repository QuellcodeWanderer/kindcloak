#!/usr/bin/env bash
# Deploy and inspect Keycloak: deploy | wait | info | logs | diagnose | reset | undeploy
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

SCRIPTS="$ROOT/scripts"


cmd_deploy() {
  require_cluster
  need helm
  load_credentials
  # The chart adds "-postgres"; a StatefulSet's pods then carry "<name>-<hash>" as a
  # label value, which ends at 63 characters.
  [ "${#RELEASE}" -le 40 ] || die "RELEASE must not be longer than 40 characters"
  # Before anything is installed, not after 'helm upgrade'.
  need_number ROLLOUT_TIMEOUT KIND_WORKERS

  local workers
  workers="$(cluster_nodes | grep -c -- '-worker' || true)"
  if [ "$workers" -lt "$KIND_WORKERS" ]; then
    warn "the active scenarios ask for $KIND_WORKERS worker node(s) but the cluster has $workers."
    warn "run 'make down && make up SCENARIOS=\"$SCENARIOS\"' to get them."
  fi

  local previous
  if [ -f "$STATE/scenarios" ] && previous="$(cat "$STATE/scenarios")" && [ "$previous" != "$SCENARIOS" ]; then
    warn "scenarios changed from '${previous:-none}' to '${SCENARIOS:-none}'."
    warn "if the new set swaps the database or the admin user, run 'make reset' first."
  fi
  # Remembered before anything is installed: after a deploy that failed half way,
  # 'make deploy' goes on with this set and 'make undeploy' removes what its hooks left.
  printf '%s\n' "$SCENARIOS" >"$STATE/scenarios"

  k get namespace "$NAMESPACE" >/dev/null 2>&1 || k create namespace "$NAMESPACE" >/dev/null
  run_hooks pre-deploy

  local image pull_policy=IfNotPresent image_id="" scenario
  image="$(bash "$SCRIPTS/image.sh" resolve)"
  if is_local_image "$image"; then
    pull_policy=Never
    image_id="$("$CONTAINER_ENGINE" image inspect -f '{{.Id}}' "$image")"
  elif is_moving_tag "$image"; then
    # A moving tag: pull on every start, and roll out at most once a day, so that a
    # deploy picks up the newest build without restarting Keycloak on every deploy.
    # (Under an overlay, image.sh pulls the tag itself and the overlay image is local.)
    pull_policy=Always
    image_id="$(date +%F)"
  fi

  set -- upgrade --install "$RELEASE" "$ROOT/charts/keycloak" --namespace "$NAMESPACE"
  for scenario in $SCENARIOS; do
    [ -f "$ROOT/scenarios/$scenario/values.yaml" ] && set -- "$@" -f "$ROOT/scenarios/$scenario/values.yaml"
  done
  [ -f "$ROOT/config/values.local.yaml" ] && set -- "$@" -f "$ROOT/config/values.local.yaml"
  # --set-literal takes a value as it is. --set-string would read commas, backslashes
  # and a leading brace in it: a password '{x}' became '[x]', '\d' in an argument 'd'.
  set -- "$@" \
    --set-literal "image.ref=$image" \
    --set-string "image.pullPolicy=$pull_policy" \
    --set-string "image.id=$image_id" \
    --set-literal "admin.username=$ADMIN_USERNAME" \
    --set-literal "admin.password=$ADMIN_PASSWORD" \
    --set-literal "database.builtin.image=$POSTGRES_IMAGE"
  [ -n "$KEYCLOAK_COMMAND" ] && set -- "$@" --set-literal "command=$KEYCLOAK_COMMAND"
  [ -n "$KEYCLOAK_FEATURES" ] && set -- "$@" --set-literal "features=$KEYCLOAK_FEATURES"
  [ -n "$KEYCLOAK_REPLICAS" ] && set -- "$@" --set "replicas=$KEYCLOAK_REPLICAS"
  [ -n "$KEYCLOAK_LOG_LEVEL" ] && set -- "$@" --set-literal "logLevel=$KEYCLOAK_LOG_LEVEL"
  local arg index=0
  set -f # split at spaces only: an argument like --spi-x=[a] is not a file name pattern
  for arg in $KEYCLOAK_EXTRA_ARGS; do
    set -- "$@" --set-literal "userArgs[$index]=$arg"
    index=$((index + 1))
  done
  set +f
  [ "$KEYCLOAK_DEBUG" = 1 ] && set -- "$@" --set debug.enabled=true
  [ "$KEYCLOAK_DEBUG_SUSPEND" = 1 ] && set -- "$@" --set debug.suspend=true
  # Helm 4 applies server-side and stops when a field the chart sets was changed behind
  # its back (kubectl scale, edit, set image). A deploy takes such fields back instead,
  # as it always did with Helm 3 - which does not know the flag. Helm 4 refuses the flag
  # for a release that is applied client-side (one that Helm 3 installed); such a
  # release takes the fields back without it.
  if helm upgrade --help 2>/dev/null | grep -e '--force-conflicts' >/dev/null &&
    ! helm get metadata "$RELEASE" --namespace "$NAMESPACE" -o json 2>/dev/null |
      grep -E '"applyMethod": *"csa"' >/dev/null; then
    set -- "$@" --force-conflicts
  fi

  info "Deploying Keycloak ($image)"
  helm "$@" >/dev/null

  cmd_wait
  run_hooks post-deploy

  case "$BOOTSTRAP" in
    kindcloak) bash "$SCRIPTS/bootstrap.sh" ;;
    upstream | none) ;;
    *) die "BOOTSTRAP must be kindcloak, upstream or none" ;;
  esac
  cmd_info
}

# waiting_reasons - "<reason> <restart count>" for every container that is waiting right
# now in the pods of the current rollout. Pods of an earlier rollout do not count: one of
# them may still be crashing while its replacement starts. Init containers are included:
# the one that waits for the database runs the Keycloak image, so a missing image shows up
# there first. A failed API call (e.g. right after an engine restart) prints nothing.
waiting_reasons() {
  local selector="app.kubernetes.io/name=keycloak,app.kubernetes.io/instance=$RELEASE" hash
  # The ReplicaSet with the highest revision belongs to the current rollout.
  hash="$(k -n "$NAMESPACE" get replicasets -l "$selector" \
    -o jsonpath='{range .items[*]}{.metadata.annotations.deployment\.kubernetes\.io/revision}{" "}{.metadata.labels.pod-template-hash}{"\n"}{end}' 2>/dev/null |
    awk '$1 + 0 >= max { max = $1 + 0; hash = $2 } END { print hash }' || true)"
  [ -z "$hash" ] || selector="$selector,pod-template-hash=$hash"
  k -n "$NAMESPACE" get pods -l "$selector" \
    -o jsonpath='{range .items[*]}{range .status.initContainerStatuses[*]}{.state.waiting.reason}{" "}{.restartCount}{"\n"}{end}{range .status.containerStatuses[*]}{.state.waiting.reason}{" "}{.restartCount}{"\n"}{end}{end}' 2>/dev/null || true
}

# Wait for the rollout, but give up early when the new pod keeps crashing or cannot get
# its image.
cmd_wait() {
  require_cluster
  local deadline reasons restarts image_errors=0 suspended=0
  need_number ROLLOUT_TIMEOUT
  deadline=$(($(date +%s) + ROLLOUT_TIMEOUT))
  # KEYCLOAK_DEBUG_SUSPEND only has an effect together with KEYCLOAK_DEBUG.
  if [ "$KEYCLOAK_DEBUG" = 1 ] && [ "$KEYCLOAK_DEBUG_SUSPEND" = 1 ]; then suspended=1; fi
  if [ "$suspended" = 1 ]; then
    # The JVM does not start before a debugger attaches; how long that takes is up to
    # the person at the debugger.
    info "Waiting for Keycloak to become ready - it waits for a debugger on localhost:${KEYCLOAK_DEBUG_PORT} (no timeout)"
  else
    info "Waiting for Keycloak to become ready (timeout ${ROLLOUT_TIMEOUT}s)"
  fi
  while :; do
    if k -n "$NAMESPACE" rollout status "deployment/$RELEASE" --timeout=10s >/dev/null 2>&1; then
      ok "Keycloak is ready"
      return 0
    fi
    # Only containers that are waiting right now count: a pod that restarted long ago is
    # no reason to give up.
    reasons="$(waiting_reasons)"
    restarts="$(printf '%s\n' "$reasons" |
      awk '$1 == "CrashLoopBackOff" && $2 > max { max = $2 } END { print max + 0 }')"
    if [ "${restarts:-0}" -ge 3 ]; then
      warn "Keycloak keeps crashing"
      break
    fi
    # An image that must not be pulled never arrives by waiting. A failed pull can be a
    # hiccup of the registry, so it has to show up three times in a row.
    case "$reasons" in
      *ErrImageNeverPull* | *InvalidImageName*) image_errors=3 ;;
      *ImagePullBackOff* | *ErrImagePull*) image_errors=$((image_errors + 1)) ;;
      *) image_errors=0 ;;
    esac
    if [ "$image_errors" -ge 3 ]; then
      warn "Keycloak cannot get its image"
      break
    fi
    if [ "$suspended" != 1 ] && [ "$(date +%s)" -ge "$deadline" ]; then
      warn "timed out after ${ROLLOUT_TIMEOUT}s"
      break
    fi
    # 'rollout status' returns at once when the API server does not answer or the
    # Deployment has exceeded its progress deadline; do not spin then.
    sleep 2
  done
  cmd_diagnose || true
  explain_failure
  die "Keycloak did not become ready"
}

# Turn well-known startup errors into a next step.
explain_failure() {
  local logs reasons selector="app.kubernetes.io/name=keycloak,app.kubernetes.io/instance=$RELEASE"
  # A container that never started has no log; its problem is in the pod status.
  reasons="$(waiting_reasons)"
  case "$reasons" in
    *ErrImageNeverPull*)
      warn "The image is not on the cluster nodes. 'make deploy' loads it again; 'make info' shows which image that is."
      return 0
      ;;
    *ImagePullBackOff* | *ErrImagePull* | *InvalidImageName*)
      warn "The cluster cannot pull the image - check its name and tag ('make info' shows it)."
      warn "Go back to the default image: make kc-release"
      return 0
      ;;
  esac
  logs="$(
    k -n "$NAMESPACE" logs -l "$selector" -c keycloak --tail=200 2>/dev/null || true
    k -n "$NAMESPACE" logs -l "$selector" -c keycloak --tail=200 --previous 2>/dev/null || true
  )"
  case "$logs" in
    *"Incorrect state of migration"*)
      warn "The database was created by a different kind of Keycloak build (release vs. snapshot)."
      warn "Start from an empty database:   make reset deploy"
      warn "Or test the upgrade on purpose: make deploy KEYCLOAK_EXTRA_ARGS=\"--spi-datastore-legacy-allow-migrate-existing-database-to-snapshot=true\""
      ;;
  esac
}

cmd_info() {
  load_credentials
  local scenario
  cat >&2 <<EOF

  Keycloak        http://localhost:${HTTP_PORT}
  Admin console   http://localhost:${HTTP_PORT}/admin   (${ADMIN_USERNAME} / ${ADMIN_PASSWORD})
  Health/metrics  http://localhost:${MGMT_PORT}/health/ready  http://localhost:${MGMT_PORT}/metrics
  Image           $(bash "$SCRIPTS/image.sh" current)
  Scenarios       ${SCENARIOS:-none}
  kubectl         export KUBECONFIG=${KUBECONFIG}
EOF
  for scenario in $SCENARIOS; do
    if [ -f "$ROOT/scenarios/$scenario/info.sh" ]; then
      bash "$ROOT/scenarios/$scenario/info.sh" >&2
    fi
  done
  echo >&2
}

cmd_logs() {
  require_cluster
  local follow=""
  [ "${FOLLOW:-0}" != 1 ] || follow=-f
  # shellcheck disable=SC2086  # empty or one flag
  k -n "$NAMESPACE" logs "deployment/$RELEASE" -c keycloak --tail="${TAIL:-200}" $follow
}

cmd_diagnose() {
  require_cluster
  local pod
  info "Pods in namespace $NAMESPACE"
  k -n "$NAMESPACE" get pods -o wide >&2 || true
  info "Recent warning events"
  k -n "$NAMESPACE" get events --field-selector type=Warning --sort-by=.lastTimestamp 2>/dev/null | tail -15 >&2 || true
  for pod in $(k -n "$NAMESPACE" get pods -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.containerStatuses[*].ready}{"\n"}{end}' | awk '{ bad = (NF == 1); for (i = 2; i <= NF; i++) if ($i != "true") bad = 1 } bad { print $1 }'); do
    info "Last log lines of $pod"
    k -n "$NAMESPACE" logs "$pod" --all-containers --tail=30 >&2 2>/dev/null || true
  done
}

# Throw away all Keycloak data (database, Terraform state) but keep the cluster.
cmd_reset() {
  require_cluster
  need helm
  info "Removing Keycloak, its database and the Terraform state"
  # Nothing here may fail quietly: after "removed" the next deploy must find no old data.
  k get namespaces >/dev/null 2>&1 ||
    die "the cluster '$CLUSTER_NAME' does not answer - is its node running? ('$CONTAINER_ENGINE ps -a' shows it)"
  if k get namespace "$NAMESPACE" >/dev/null 2>&1; then
    if helm status "$RELEASE" --namespace "$NAMESPACE" >/dev/null 2>&1; then
      helm uninstall "$RELEASE" --namespace "$NAMESPACE" >/dev/null ||
        die "could not uninstall the release '$RELEASE'"
    else
      # Nothing of that name. A release of this chart under another name is Keycloak
      # with a mistyped RELEASE: stop before its Terraform state goes. Other releases
      # (a scenario's add-ons) are none of reset's business.
      local others
      others="$(helm list --namespace "$NAMESPACE" |
        awk 'NR > 1 && $(NF - 1) ~ /^keycloak-[0-9]/ { printf "%s ", $1 }')" ||
        die "could not list the releases in namespace '$NAMESPACE'"
      [ -z "$others" ] ||
        die "no release '$RELEASE' in namespace '$NAMESPACE' - Keycloak is installed there as '${others% }': make reset RELEASE=${others%% *}"
    fi
    # Only the volumes of this release - the built-in PostgreSQL's and what CloudNativePG
    # left - so that a scenario's own volumes in the namespace stay. A volume is only
    # deleted once no pod uses it any more.
    local selector
    for selector in "app.kubernetes.io/instance=$RELEASE" "cnpg.io/cluster=$RELEASE-db"; do
      k -n "$NAMESPACE" delete pvc -l "$selector" --wait=true --timeout=180s >/dev/null ||
        die "the database volume of '$RELEASE' in namespace '$NAMESPACE' is still in use ('kubectl -n $NAMESPACE get pvc,pods' shows by what)"
    done
    k -n "$NAMESPACE" delete secret,lease -l tfstate=true >/dev/null ||
      die "could not delete the Terraform state in namespace '$NAMESPACE'"
  fi
  rm -rf "$STATE/tf"
  ok "Keycloak removed - 'make deploy' starts from an empty database"
}

cmd_undeploy() {
  require_cluster
  need helm
  cmd_reset
  local scenario reversed=""
  for scenario in $SCENARIOS; do reversed="$scenario $reversed"; done
  SCENARIOS="$reversed" run_hooks uninstall
  rm -f "$STATE/scenarios"
}

case "${1:-}" in
  deploy) cmd_deploy ;;
  wait) cmd_wait ;;
  info) cmd_info ;;
  logs) cmd_logs ;;
  diagnose) cmd_diagnose ;;
  reset) cmd_reset ;;
  undeploy) cmd_undeploy ;;
  *) die "usage: $0 deploy|wait|info|logs|diagnose|reset|undeploy" ;;
esac
