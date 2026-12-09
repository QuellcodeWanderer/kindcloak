#!/usr/bin/env bash
# Shared helpers for all kindcloak scripts. Source it, do not execute it.
# Must stay compatible with bash 3.2 (the bash that ships with macOS).

set -euo pipefail

# With CDPATH exported, 'cd' prints the directory it found and breaks every $(cd ... && pwd).
unset CDPATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# The state directory comes from the environment only, and is exported as an absolute
# path: every script and every hook must agree on it, also after Terraform has changed
# the working directory. A relative path counts from the checkout.
STATE="${KINDCLOAK_STATE:-$ROOT/.kindcloak}"
# zsh passes 'make up KINDCLOAK_STATE=~/lab2' on unexpanded; without this the directory
# would be created under the name '~' in the checkout.
# shellcheck disable=SC2088  # the literal character is meant
case "$STATE" in
  '~') STATE="$HOME" ;;
  '~/'*) STATE="$HOME/${STATE#??}" ;;
esac
case "$STATE" in /*) ;; *) STATE="$ROOT/$STATE" ;; esac
export KINDCLOAK_STATE="$STATE"

# --- output -------------------------------------------------------------------

if [ -t 2 ] && [ -z "${NO_COLOR:-}" ]; then
  c_blue=$'\033[1;34m' c_green=$'\033[1;32m' c_yellow=$'\033[1;33m' c_red=$'\033[1;31m' c_off=$'\033[0m'
else
  c_blue='' c_green='' c_yellow='' c_red='' c_off=''
fi

info() { printf '%s==>%s %s\n' "$c_blue" "$c_off" "$*" >&2; }
ok()   { printf '%s ok%s %s\n' "$c_green" "$c_off" "$*" >&2; }
warn() { printf '%swarn%s %s\n' "$c_yellow" "$c_off" "$*" >&2; }
die()  { printf '%serror%s %s\n' "$c_red" "$c_off" "$*" >&2; exit 1; }

# --- state directory ----------------------------------------------------------

# A directory that kindcloak creates, or finds empty, gets a marker. Another directory with
# content is never used as state directory: 'make down' and 'make clean' delete in there.
# The default directory needs no marker.
if [ ! -d "$STATE" ] || [ -z "$(ls -A "$STATE")" ]; then
  mkdir -p "$STATE"
  : >"$STATE/.kindcloak-state"
elif [ "$STATE" != "$ROOT/.kindcloak" ] && [ ! -f "$STATE/.kindcloak-state" ]; then
  die "'$STATE' is not a kindcloak state directory (no .kindcloak-state in it) - check KINDCLOAK_STATE"
fi

# --- configuration ------------------------------------------------------------

# Remember what was set explicitly (environment or make command line) before
# any file is loaded; some settings behave differently when given explicitly.
# Exported so that nested script calls do not mistake a default for a choice.
if [ -z "${KEYCLOAK_IMAGE_EXPLICIT+x}" ]; then
  export KEYCLOAK_IMAGE_EXPLICIT="${KEYCLOAK_IMAGE:-}"
fi

# load_env_file FILE - reads KEY=VALUE lines; a key that is already set wins.
load_env_file() {
  local file="$1" line key value
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in '' | '#'*) continue ;; esac
    case "$line" in *=*) ;; *) continue ;; esac
    key="${line%%=*}"
    value="${line#*=}"
    case "$key" in
      '' | [0-9]* | *[!A-Za-z0-9_]*) die "$file: invalid key '$key'" ;;
    esac
    case "$value" in
      \"*\") value="${value#\"}" value="${value%\"}" ;;
      \'*\') value="${value#\'}" value="${value%\'}" ;;
    esac
    if eval "[ -z \"\${$key+x}\" ]"; then
      export "$key=$value"
    fi
  done <"$file"
}

if [ -f "$ROOT/config/local.env" ] && grep -q '^KINDCLOAK_STATE=' "$ROOT/config/local.env"; then
  die "config/local.env: KINDCLOAK_STATE is read from the environment only (export KINDCLOAK_STATE=...)"
fi
load_env_file "$ROOT/config/local.env"

# Active scenarios: explicit > config/local.env > what the last deploy used.
_remembered=0
if [ -z "${SCENARIOS+x}" ]; then
  if [ -f "$STATE/scenarios" ]; then
    SCENARIOS="$(cat "$STATE/scenarios")"
    _remembered=1
  else
    SCENARIOS=""
  fi
fi
[ "$SCENARIOS" = "none" ] && SCENARIOS=""

# A scenario named now must exist. A remembered one that has gone (a renamed or removed
# own scenario) is dropped with a warning, so that down, reset and info still work.
_known=""
for _scenario in $SCENARIOS; do
  if [ ! -d "$ROOT/scenarios/$_scenario" ]; then
    [ "$_remembered" = 1 ] ||
      die "unknown scenario '$_scenario' (available: $(cd "$ROOT/scenarios" && echo *))"
    warn "the remembered scenario '$_scenario' no longer exists - ignoring it"
    continue
  fi
  _known="$_known $_scenario"
  load_env_file "$ROOT/scenarios/$_scenario/scenario.env"
done
SCENARIOS="${_known# }"
export SCENARIOS
unset _scenario _known _remembered

load_env_file "$ROOT/config/defaults.env"

export KUBECONFIG="$STATE/kubeconfig"
# The lab's kubeconfig decides which cluster helm talks to, not what the shell exports
# for another cluster. Within that file it is the context of CLUSTER_NAME, not the
# current one: a second cluster that was written into the same file must not be hit.
unset HELM_KUBEAPISERVER HELM_KUBETOKEN HELM_KUBEASUSER HELM_KUBECAFILE
export HELM_KUBECONTEXT="kind-$CLUSTER_NAME"
: "${KINDCLOAK_URL:=http://localhost:${HTTP_PORT}}"
export KINDCLOAK_URL

# name:nodePort:hostPort - the one place that maps host ports to NodePorts.
port_table() {
  cat <<EOF
http:30080:${HTTP_PORT}
https:30443:${HTTPS_PORT}
mtls:30444:${MTLS_PORT}
management:30900:${MGMT_PORT}
debug:30505:${KEYCLOAK_DEBUG_PORT}
mailpit:30025:${MAILPIT_PORT}
ldap:30389:${LDAP_PORT}
grafana:30300:${GRAFANA_PORT}
prometheus:30090:${PROMETHEUS_PORT}
jaeger:30686:${JAEGER_PORT}
EOF
}

# --- small utilities ----------------------------------------------------------

have() { command -v "$1" >/dev/null 2>&1; }

need() {
  local tool
  for tool in "$@"; do
    have "$tool" || die "'$tool' is not installed or not on PATH (run 'make doctor')"
  done
}

# abspath PATH - resolves a path relative to the repository root. A leading ~ is the
# home directory: zsh passes 'make kc KEYCLOAK_SRC=~/src/keycloak' on unexpanded.
abspath() {
  local path="$1"
  # shellcheck disable=SC2088  # the literal character is meant
  case "$path" in
    '~') path="$HOME" ;;
    '~/'*) path="$HOME/${path#??}" ;;
  esac
  case "$path" in
    /*) printf '%s\n' "$path" ;;
    *) printf '%s\n' "$ROOT/$path" ;;
  esac
}

# need_number NAME... - stops when one of these settings is not a whole number. A leading
# zero is refused as well: the shell would read the number as octal.
need_number() {
  local name value
  for name in "$@"; do
    eval "value=\"\${$name}\""
    case "$value" in
      '' | *[!0-9]* | 0?*) die "$name must be a whole number, not '$value'" ;;
    esac
  done
}

random_hex() { od -An -N"${1:-16}" -tx1 /dev/urandom | tr -d ' \n'; }

sha256_stdin() {
  if have sha256sum; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi
}

host_os() { uname -s | tr '[:upper:]' '[:lower:]'; }

host_arch() {
  case "$(uname -m)" in
    x86_64 | amd64) echo amd64 ;;
    arm64 | aarch64) echo arm64 ;;
    *) uname -m ;;
  esac
}

is_wsl() { [ -r /proc/version ] && grep -qi microsoft /proc/version; }

# ver_ge A B - true when version A >= version B (numeric, dot separated).
ver_ge() {
  local a b i x y
  a="$(printf '%s' "$1" | sed 's/^[^0-9]*//; s/[^0-9.].*$//')"
  b="$(printf '%s' "$2" | sed 's/^[^0-9]*//; s/[^0-9.].*$//')"
  for i in 1 2 3; do
    x="$(printf '%s' "$a" | cut -d. -f"$i")"
    y="$(printf '%s' "$b" | cut -d. -f"$i")"
    x="${x:-0}" y="${y:-0}"
    [ "$x" -gt "$y" ] && return 0
    [ "$x" -lt "$y" ] && return 1
  done
  return 0
}

# --- credentials --------------------------------------------------------------

# Generated values live in .kindcloak/credentials.env so they survive re-runs.
load_credentials() {
  local file="$STATE/credentials.env"
  # An empty value from the defaults means "not chosen", so the stored one applies.
  [ -n "${ADMIN_PASSWORD:-}" ] || unset ADMIN_PASSWORD
  [ -n "${TF_CLIENT_SECRET:-}" ] || unset TF_CLIENT_SECRET
  # Create the file private before anything secret goes into it.
  [ -f "$file" ] || (umask 077 && : >"$file")
  load_env_file "$file"
  if [ -z "${ADMIN_PASSWORD:-}" ]; then
    ADMIN_PASSWORD="$(random_hex 12)"
    printf 'ADMIN_PASSWORD=%s\n' "$ADMIN_PASSWORD" >>"$file"
  fi
  if [ -z "${TF_CLIENT_SECRET:-}" ]; then
    TF_CLIENT_SECRET="$(random_hex 16)"
    printf 'TF_CLIENT_SECRET=%s\n' "$TF_CLIENT_SECRET" >>"$file"
  fi
  chmod 600 "$file" 2>/dev/null || true
  export ADMIN_PASSWORD TF_CLIENT_SECRET
}

# unset_provider_env - the Keycloak provider reads more from the environment than the
# lab sets. What the shell still exports from other work would win: with a user name and
# a password the provider logs in with those instead of the lab's client.
unset_provider_env() {
  unset KEYCLOAK_USER KEYCLOAK_PASSWORD KEYCLOAK_ACCESS_TOKEN KEYCLOAK_JWT_SIGNING_KEY \
    KEYCLOAK_JWT_TOKEN KEYCLOAK_JWT_TOKEN_FILE KEYCLOAK_ADMIN_URL KEYCLOAK_BASE_PATH
}

# --- cluster ------------------------------------------------------------------

# The context is named, see HELM_KUBECONTEXT above.
k() { kubectl --context "kind-$CLUSTER_NAME" "$@"; }

# kind_clusters - names of all kind clusters. Fails when kind cannot ask the container
# engine: "no answer" must never be read as "no cluster".
kind_clusters() { kind get clusters 2>/dev/null; }

cluster_exists() {
  local clusters
  clusters="$(kind_clusters)" ||
    die "cannot list the kind clusters - is $CONTAINER_ENGINE running? ('make doctor' checks it)"
  printf '%s\n' "$clusters" | grep -Fx -- "$CLUSTER_NAME" >/dev/null
}

# cluster_id - what tells this cluster from another one of the same name: the ID of the
# container that is its control plane. It survives a restart of the container engine.
cluster_id() {
  "$CONTAINER_ENGINE" inspect --format '{{.Id}}' "$CLUSTER_NAME-control-plane" 2>/dev/null
}

# own_cluster - true when the cluster was created from this state directory.
own_cluster() {
  local id
  id="$(cluster_id)" && [ -n "$id" ] && [ -f "$STATE/cluster-id" ] && [ "$(cat "$STATE/cluster-id")" = "$id" ]
}

# require_own_cluster - a cluster is the lab's only when this state directory created it.
# The name alone is not enough: a second checkout uses the same default name, and its
# 'make reset' or 'make down' would otherwise hit the first one's cluster.
require_own_cluster() {
  own_cluster && return 0
  die "cluster '$CLUSTER_NAME' was not created from this state directory (${STATE}) - it belongs to another checkout or lab.
      Give this lab its own cluster: docs/how-to/run-a-second-lab.md
      Or, if nobody needs that cluster any more: kind delete cluster --name $CLUSTER_NAME"
}

require_cluster() {
  need kind kubectl
  cluster_exists || die "cluster '$CLUSTER_NAME' does not exist (run 'make up')"
  require_own_cluster
  [ -f "$KUBECONFIG" ] || kind export kubeconfig --name "$CLUSTER_NAME" --kubeconfig "$KUBECONFIG" >/dev/null
}

cluster_nodes() { kind get nodes --name "$CLUSTER_NAME"; }

# is_local_image REF - images built by kindcloak never exist in a registry.
is_local_image() {
  case "$1" in kindcloak/*) return 0 ;; *) return 1 ;; esac
}

# is_moving_tag REF - tags whose content changes: they are pulled again instead of
# trusting the copy that is already there. A reference without a tag means 'latest'.
is_moving_tag() {
  case "${1##*/}" in
    *@*) return 1 ;;
    *:nightly | *:latest) return 0 ;;
    *:*) return 1 ;;
    *) return 0 ;;
  esac
}

# load_image REF - copies a locally built image into every cluster node.
load_image() {
  local image="$1" node arch log="$STATE/kind-load.log"
  info "Loading $image into cluster '$CLUSTER_NAME'"
  if kind load docker-image "$image" --name "$CLUSTER_NAME" >"$log" 2>&1; then
    return 0
  fi
  # Docker's containerd image store can make 'kind load' fail; import directly.
  warn "'kind load' failed (details: ${log#"$ROOT"/}); importing with ctr instead"
  for node in $(cluster_nodes); do
    arch="$("$CONTAINER_ENGINE" exec "$node" uname -m)"
    case "$arch" in x86_64) arch=amd64 ;; aarch64) arch=arm64 ;; esac
    "$CONTAINER_ENGINE" save "$image" |
      "$CONTAINER_ENGINE" exec -i "$node" ctr --namespace=k8s.io images import --platform "linux/$arch" - >>"$log" 2>&1 ||
      die "could not import $image into node $node (details: ${log#"$ROOT"/})"
  done
}

# --- scenarios ----------------------------------------------------------------

# run_hooks NAME [ARGS...] - runs scenarios/<s>/<NAME>.sh for every active scenario.
run_hooks() {
  local hook="$1" scenario script
  shift
  for scenario in $SCENARIOS; do
    script="$ROOT/scenarios/$scenario/$hook.sh"
    if [ -f "$script" ]; then
      info "Scenario '$scenario': $hook"
      bash "$script" "$@"
    fi
  done
}

# keycloak_pod - name of one ready Keycloak pod. A pod that is being deleted is left out:
# after a rollout the old pods are still running and ready for a moment.
keycloak_pod() {
  k -n "$NAMESPACE" get pod -l "app.kubernetes.io/name=keycloak,app.kubernetes.io/instance=$RELEASE" \
    --field-selector=status.phase=Running \
    -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.containerStatuses[0].ready}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' |
    awk '$2 == "true" && NF == 2 && !found { print $1; found = 1 }'
}
