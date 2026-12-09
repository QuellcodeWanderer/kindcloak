#!/usr/bin/env bash
# Manage the kind cluster: doctor | up | down | status | config
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

render_config() {
  local name node_port host_port i
  cat <<EOF
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: ${CLUSTER_NAME}
nodes:
  - role: control-plane
EOF
  [ -n "$KIND_NODE_IMAGE" ] && printf '    image: %s\n' "$KIND_NODE_IMAGE"
  printf '    extraPortMappings:\n'
  port_table | while IFS=: read -r name node_port host_port; do
    cat <<EOF
      # ${name}
      - containerPort: ${node_port}
        hostPort: ${host_port}
        listenAddress: "${LISTEN_ADDRESS}"
        protocol: TCP
EOF
  done
  i=0
  while [ "$i" -lt "$KIND_WORKERS" ]; do
    printf '  - role: worker\n'
    [ -n "$KIND_NODE_IMAGE" ] && printf '    image: %s\n' "$KIND_NODE_IMAGE"
    i=$((i + 1))
  done
}

# The lab's URLs, the smoke tests, Terraform and the TLS certificates all use localhost,
# so the ports must listen on loopback: only (127.0.0.1) or on every address (0.0.0.0).
check_listen_address() {
  case "$LISTEN_ADDRESS" in
    127.0.0.1 | 0.0.0.0) ;;
    *) die "LISTEN_ADDRESS must be 127.0.0.1 or 0.0.0.0, not '$LISTEN_ADDRESS' - the lab is reached through localhost" ;;
  esac
}

# What the kind configuration is made of, checked before anything is created.
check_cluster_settings() {
  check_listen_address
  need_number KIND_WORKERS HTTP_PORT HTTPS_PORT MTLS_PORT MGMT_PORT KEYCLOAK_DEBUG_PORT \
    MAILPIT_PORT LDAP_PORT GRAFANA_PORT PROMETHEUS_PORT JAEGER_PORT
}

# local_addresses - the IPv4 addresses a port has to be free on. With 0.0.0.0 that is
# every address of this machine: a port that another program holds on one of them only
# does not answer on loopback, but still blocks the cluster.
local_addresses() {
  echo 127.0.0.1
  [ "$LISTEN_ADDRESS" = 0.0.0.0 ] || return 0
  if have ifconfig; then
    ifconfig 2>/dev/null | awk '$1 == "inet" { sub(/^addr:/, "", $2); print $2 }'
  elif have ip; then
    ip -4 -o addr show 2>/dev/null | awk '{ sub(/\/.*/, "", $4); print $4 }'
  fi | grep -v '^127\.' || true
}

# port_in_use PORT ADDRESS... - true when something accepts connections on the port.
port_in_use() {
  local port="$1" address
  shift
  for address in "$@"; do
    if (exec 3<>"/dev/tcp/$address/$port") 2>/dev/null; then return 0; fi
  done
  return 1
}

# Print "<port> (<name>)" for every host port of the cluster that is already taken.
# kind publishes all of them, whether or not the scenario that uses one is active.
busy_host_ports() {
  local name node_port host_port addresses
  addresses="$(local_addresses)"
  port_table | while IFS=: read -r name node_port host_port; do
    # shellcheck disable=SC2086  # one address per word
    if port_in_use "$host_port" $addresses; then printf '%s (%s)\n' "$host_port" "$name"; fi
  done
}

cmd_doctor() {
  local problems=0 tool version mem_bytes mem_gib value busy port clusters

  info "Platform: $(host_os)/$(host_arch)$(is_wsl && echo ' (WSL2)')"
  check_cluster_settings

  for tool in "$CONTAINER_ENGINE" kind kubectl helm; do
    if have "$tool"; then ok "$tool found"; else
      warn "$tool is missing (required)"
      problems=$((problems + 1))
    fi
  done
  for tool in "$TF_BIN" git make; do
    if have "$tool"; then ok "$tool found"; else warn "$tool is missing (needed for most workflows)"; fi
  done
  for tool in go java; do
    if have "$tool"; then ok "$tool found"; else
      warn "$tool is missing (only needed to build from source on the host)"
    fi
  done
  if have openssl; then ok "openssl found"; else
    warn "openssl is missing (only needed for the smoke test of the scenario 'tls')"
  fi

  # A tool that is on PATH but does not run must not end the check without a word.
  if have kind; then
    version="$(kind version 2>/dev/null | awk '{print $2}' || true)"
    if [ -z "$version" ]; then
      warn "kind is on PATH but 'kind version' fails"
      problems=$((problems + 1))
    elif ! ver_ge "$version" 0.27.0; then
      warn "kind $version is older than 0.27.0"
      problems=$((problems + 1))
    fi
  fi
  if have helm; then
    version="$(helm version --template '{{.Version}}' 2>/dev/null || true)"
    if [ -z "$version" ]; then
      warn "helm is on PATH but 'helm version' fails"
      problems=$((problems + 1))
    elif ! ver_ge "$version" 3.14.0; then
      warn "helm $version is older than 3.14.0"
      problems=$((problems + 1))
    fi
  fi
  if have "$TF_BIN"; then
    version="$("$TF_BIN" version 2>/dev/null | awk 'NR == 1 { print $2 }' || true)"
    if [ -z "$version" ]; then
      warn "$TF_BIN is on PATH but '$TF_BIN version' fails"
    elif ! ver_ge "$version" 1.6.0; then
      warn "$TF_BIN $version is older than 1.6.0"
    fi
  fi
  if have java; then
    # macOS ships a 'java' that only says that no JDK is installed, and fails.
    version="$(java -version 2>&1 | awk -F'"' '/version/ && !found { print $2; found = 1 }' || true)"
    case "${version%%.*}" in
      '') warn "java is on PATH but does not run - no JDK installed? (only needed to build Keycloak on the host)" ;;
      17 | 21 | 25) ok "JDK $version can build Keycloak" ;;
      *) warn "JDK $version: Keycloak builds need JDK 17, 21 or 25" ;;
    esac
  fi

  if have "$CONTAINER_ENGINE"; then
    # Docker reports the memory as .MemTotal, Podman as .Host.MemTotal.
    if { mem_bytes="$("$CONTAINER_ENGINE" info --format '{{.MemTotal}}' 2>/dev/null)" ||
      mem_bytes="$("$CONTAINER_ENGINE" info --format '{{.Host.MemTotal}}' 2>/dev/null)"; } &&
      [ -n "$mem_bytes" ]; then
      # Rounded: an engine that was given 6 GB reports a little less (the kernel's share).
      mem_gib=$(((mem_bytes + 536870912) / 1073741824))
      if [ "$mem_gib" -lt 6 ]; then
        warn "the container engine has only ${mem_gib} GiB RAM; give it at least 6 GiB (8+ for 'ha' or 'observability')"
        problems=$((problems + 1))
      else
        ok "container engine reachable, ${mem_gib} GiB RAM"
      fi
    else
      warn "cannot talk to $CONTAINER_ENGINE - is the daemon running?"
      problems=$((problems + 1))
    fi
  fi

  # Without a container engine there is no list of clusters; that was reported above.
  if have kind && clusters="$(kind_clusters)" &&
    printf '%s\n' "$clusters" | grep -Fx -- "$CLUSTER_NAME" >/dev/null; then
    if own_cluster; then
      ok "cluster '$CLUSTER_NAME' exists (host ports are not re-checked)"
    else
      warn "a cluster named '$CLUSTER_NAME' exists, but another checkout or lab created it; this lab needs its own (docs/how-to/run-a-second-lab.md)"
      problems=$((problems + 1))
    fi
  else
    busy="$(busy_host_ports)"
    if [ -n "$busy" ]; then
      while IFS= read -r port; do
        warn "host port $port is already in use; change it in config/local.env"
        problems=$((problems + 1))
      done <<EOF
$busy
EOF
      info "the cluster publishes all its ports, also those of scenarios you do not use"
    else
      ok "host ports are free"
    fi
  fi

  if [ "$(host_os)" = linux ]; then
    value="$(cat /proc/sys/fs/inotify/max_user_instances 2>/dev/null || echo 0)"
    [ "$value" -ge 512 ] || warn "fs.inotify.max_user_instances=$value; multi-node clusters need >= 512"
    value="$(cat /proc/sys/fs/inotify/max_user_watches 2>/dev/null || echo 0)"
    [ "$value" -ge 524288 ] || warn "fs.inotify.max_user_watches=$value; multi-node clusters need >= 524288"
    if is_wsl; then
      case "$ROOT" in
        /mnt/*) warn "this checkout is on the Windows filesystem ($ROOT); builds are much faster inside the WSL filesystem (~/...)" ;;
      esac
    fi
  fi

  if [ -d "$(abspath "$KEYCLOAK_SRC")" ]; then
    ok "Keycloak source: $(abspath "$KEYCLOAK_SRC")"
  else
    info "no Keycloak source at $KEYCLOAK_SRC (only needed for 'make kc')"
  fi
  if [ -d "$(abspath "$PROVIDER_SRC")" ]; then
    ok "provider source: $(abspath "$PROVIDER_SRC")"
  else
    info "no provider source at $PROVIDER_SRC (only needed for 'make provider-build')"
  fi

  if [ "$problems" -gt 0 ]; then
    die "$problems problem(s) found - see docs/how-to/ for platform setup"
  fi
  ok "ready"
}

cmd_up() {
  need "$CONTAINER_ENGINE" kind kubectl
  check_cluster_settings
  local config="$STATE/kind-config.yaml" wanted
  wanted="$(render_config)"

  if cluster_exists; then
    require_own_cluster
    if [ -f "$config" ] && [ "$wanted" != "$(cat "$config")" ]; then
      warn "cluster '$CLUSTER_NAME' was created with different ports or another node count."
      warn "new ports or more nodes need 'make down && make up'; spare worker nodes do no harm."
    fi
    kind export kubeconfig --name "$CLUSTER_NAME" --kubeconfig "$KUBECONFIG" >/dev/null
    info "Cluster '$CLUSTER_NAME' already exists"
  else
    local busy port
    busy="$(busy_host_ports)"
    if [ -n "$busy" ]; then
      while IFS= read -r port; do
        warn "host port $port is already in use"
      done <<EOF
$busy
EOF
      die "the cluster publishes all its ports, also those of scenarios you do not use; pick free ones in config/local.env"
    fi
    printf '%s\n' "$wanted" >"$config"
    info "Creating cluster '$CLUSTER_NAME' (1 control plane, $KIND_WORKERS worker(s))"
    kind create cluster --name "$CLUSTER_NAME" --config "$config" --kubeconfig "$KUBECONFIG" --wait 180s
    cluster_id >"$STATE/cluster-id" || die "cannot inspect the node of cluster '$CLUSTER_NAME'"
  fi

  # After a container-engine restart the API server needs a moment.
  local tries=0
  until k get --raw /readyz >/dev/null 2>&1; do
    tries=$((tries + 1))
    [ "$tries" -lt 60 ] || die "the API server of '$CLUSTER_NAME' does not answer"
    sleep 2
  done
  k wait --for=condition=Ready nodes --all --timeout=180s >/dev/null
  ok "cluster '$CLUSTER_NAME' is ready (kubeconfig: ${KUBECONFIG#"$ROOT"/})"
}

cmd_down() {
  need kind
  if cluster_exists && ! own_cluster; then
    # Not an error: the files of this state directory still go, 'make clean' included.
    warn "cluster '$CLUSTER_NAME' was not created from this state directory - leaving it alone"
    warn "if nobody needs it any more: kind delete cluster --name $CLUSTER_NAME"
  elif cluster_exists; then
    info "Deleting cluster '$CLUSTER_NAME'"
    kind delete cluster --name "$CLUSTER_NAME"
  else
    info "Cluster '$CLUSTER_NAME' does not exist"
  fi
  # Everything that only made sense for that cluster goes with it.
  rm -rf "$STATE/kubeconfig" "$STATE/kind-config.yaml" "$STATE/cluster-id" "$STATE/tf" "$STATE/tls" "$STATE/scenarios"
}

# Delete the state directory - the one of this lab only, so that a second lab
# (KINDCLOAK_STATE) never removes the first one's password or kubeconfig.
cmd_clean() {
  # Compare physical paths: a trailing slash, a relative path or a symbolic link must not
  # get a directory past this check. Neither the checkout, the home directory nor a
  # directory that contains one of them is ever a state directory. (That it is a state
  # directory at all - kindcloak's own marker is in it - was checked when this script
  # started, see scripts/lib/common.sh.)
  local state prefix keep link="${STATE%/}"
  state="$(cd "$STATE" && pwd -P)" || die "cannot enter '$STATE' - check KINDCLOAK_STATE"
  # In a variable of its own: for "/" the prefix is empty, and newer bash versions do
  # not match a pattern that starts with a quoted expansion that leaves nothing.
  prefix="${state%/}"
  for keep in "$ROOT" "$HOME"; do
    keep="$(cd "$keep" && pwd -P)" || continue
    case "$keep/" in
      "$prefix"/*) die "refusing to delete '$STATE' - check KINDCLOAK_STATE" ;;
    esac
  done
  # The override files that pin a provider version lie next to the configurations, which
  # can be outside the checkout (TF_DIR); tf.sh noted where it wrote one.
  local override
  if [ -f "$state/tf-overrides" ]; then
    while IFS= read -r override; do
      case "$override" in */kindcloak_override.tf) rm -f "$override" ;; esac
    done <"$state/tf-overrides"
  fi
  rm -rf "$state"
  # Behind a symbolic link the directory is gone now; a dangling link would stop every
  # later command.
  if [ -L "$link" ]; then rm -f "$link"; fi
  find "$ROOT" -name kindcloak_override.tf -not -path "$ROOT/.git/*" -delete
  ok "removed ${STATE#"$ROOT"/} and generated Terraform override files"
}

cmd_status() {
  require_cluster
  k get nodes -o wide
  echo
  k get pods --all-namespaces -o wide
}

case "${1:-}" in
  doctor) cmd_doctor ;;
  up) cmd_up ;;
  down) cmd_down ;;
  clean) cmd_clean ;;
  status) cmd_status ;;
  config)
    check_cluster_settings
    render_config
    ;;
  *) die "usage: $0 doctor|up|down|clean|status|config" ;;
esac
