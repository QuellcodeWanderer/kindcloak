#!/usr/bin/env bash
# Static checks for this repository. CI runs exactly this script.
# Tools that are not installed are skipped with a warning (set STRICT=1 to fail instead).
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
cd "$ROOT" || exit 1
set +e # every check reports its own result

failed=0
fail() {
  printf '%sFAIL%s %s\n' "$c_red" "$c_off" "$*" >&2
  failed=$((failed + 1))
}
skip() {
  if [ "${STRICT:-0}" = 1 ]; then fail "$1 is not installed"; else warn "$1 is not installed - skipped"; fi
}
# For the tools that run_tool can take from a container image.
skip_tool() {
  local why="$1 is not installed and $CONTAINER_ENGINE is not running to use its image"
  if [ "${STRICT:-0}" = 1 ]; then fail "$why"; else warn "$why - skipped"; fi
}

scripts="$(find scripts scenarios -name '*.sh' | LC_ALL=C sort)"

info "Shell syntax"
for f in $scripts; do
  bash -n "$f" || fail "syntax error in $f"
done

# run_tool NAME IMAGE ARGS... - uses the installed tool, else a pinned container image.
# LINT_IN_CONTAINER=1 always uses the pinned image (CI does, so it lints with the same
# versions as everyone else).
run_tool() {
  local name="$1" image="$2"
  shift 2
  if [ "${LINT_IN_CONTAINER:-0}" != 1 ] && have "$name"; then
    "$name" "$@"
  elif have "$CONTAINER_ENGINE" && "$CONTAINER_ENGINE" info >/dev/null 2>&1; then
    "$CONTAINER_ENGINE" run --rm -v "$ROOT:/repo" -w /repo "$image" "$@"
  else
    return 127
  fi
}

info "shellcheck"
# shellcheck disable=SC2086
run_tool shellcheck "koalaman/shellcheck:$SHELLCHECK_VERSION" -x -P scripts/lib -e SC1091 $scripts
case $? in
  0) ;;
  127) skip_tool shellcheck ;;
  *) fail "shellcheck reported problems" ;;
esac

info "Executable bits"
for f in $scripts; do
  case "$f" in scripts/lib/*) continue ;; esac
  [ -x "$f" ] || fail "$f is not executable"
done

info "Helm chart"
if have helm; then
  helm lint charts/keycloak --quiet || fail "helm lint failed"
  helm template lab charts/keycloak >/dev/null || fail "chart does not render with default values"
  for values in scenarios/*/values.yaml; do
    helm template lab charts/keycloak -f "$values" >/dev/null || fail "chart does not render with $values"
  done
else
  skip helm
fi

info "Terraform formatting and validation"
if have "$TF_BIN"; then
  "$TF_BIN" fmt -check -recursive -diff . || fail "run '$TF_BIN fmt -recursive'"
  if [ "${LINT_TF_VALIDATE:-1}" = 1 ]; then
    for dir in $(find terraform scenarios -name '*.tf' -exec dirname {} \; | LC_ALL=C sort -u); do
      data="$(mktemp -d)"
      # Keep a lock file the lab created; remove only the one this check creates.
      lock_existed=0
      [ -f "$dir/.terraform.lock.hcl" ] && lock_existed=1
      trap 'rm -rf "$data"; [ "$lock_existed" = 1 ] || rm -f "$dir/.terraform.lock.hcl"; exit 130' INT TERM
      if TF_DATA_DIR="$data" "$TF_BIN" -chdir="$dir" init -backend=false -input=false >/dev/null 2>&1; then
        # The provider requires a URL; any value will do for validation.
        TF_DATA_DIR="$data" KEYCLOAK_URL=http://localhost:8080 "$TF_BIN" -chdir="$dir" validate >/dev/null ||
          fail "$TF_BIN validate failed in $dir"
      elif [ "${STRICT:-0}" = 1 ]; then
        fail "could not initialize $dir (offline?) - $TF_BIN validate did not run"
      else
        warn "could not initialize $dir (offline?) - validate skipped"
      fi
      rm -rf "$data"
      [ "$lock_existed" = 1 ] || rm -f "$dir/.terraform.lock.hcl"
      trap - INT TERM
    done
  fi
else
  skip "$TF_BIN"
fi

info "GitHub workflows"
run_tool actionlint "rhysd/actionlint:$ACTIONLINT_VERSION" -color .github/workflows/*.yml
case $? in
  0) ;;
  127) skip_tool actionlint ;;
  *) fail "actionlint reported problems" ;;
esac

info "Relative links in Markdown"
for f in $(find . \( -path ./.kindcloak -o -path ./.git \) -prune -o -name '*.md' -print | LC_ALL=C sort); do
  dir="$(dirname "$f")"
  # Every "](target)" that is not a URL, an anchor or a mail address.
  grep -o '](\([^)]*\))' "$f" | sed 's/^](//; s/)$//' | while IFS= read -r target; do
    # ../../issues and friends are GitHub URLs relative to the repository, not files.
    case "$target" in http://* | https://* | mailto:* | '#'* | ../../issues* | ../../security*) continue ;; esac
    path="${target%%#*}"
    [ -e "$dir/$path" ] || echo "$f -> $target"
  done
done >"$STATE/broken-links.txt"
if [ -s "$STATE/broken-links.txt" ]; then
  cat "$STATE/broken-links.txt" >&2
  fail "broken relative links"
fi

info "Documented settings"
# Every setting in config/defaults.env must appear in the configuration reference.
if [ -f docs/reference/configuration.md ]; then
  # shellcheck disable=SC2013  # one word per line
  for key in $(sed -n 's/^\([A-Z][A-Z0-9_]*\)=.*/\1/p' config/defaults.env); do
    grep -q "\`$key\`" docs/reference/configuration.md || fail "$key is missing in docs/reference/configuration.md"
  done
  # ... with the same default, so that a version bump in defaults.env is not forgotten
  # in the docs.
  while IFS='=' read -r key value; do
    [ -n "$value" ] || continue
    grep -F "| \`$key\` | \`$value\` |" docs/reference/configuration.md >/dev/null ||
      fail "docs/reference/configuration.md does not show $key=$value as the default"
  done <<EOF
$(grep -E '^[A-Z][A-Z0-9_]*=' config/defaults.env)
EOF
  # ... and the copies outside that page: the chart's appVersion, and every default image
  # that the chart values, reference, explanation and tutorial pages show. How-to pages
  # are left out: their examples name other versions on purpose.
  kc_tag="$(sed -n 's|^KEYCLOAK_IMAGE=quay\.io/keycloak/keycloak:||p' config/defaults.env)"
  if [ -n "$kc_tag" ]; then
    grep -F "appVersion: \"$kc_tag\"" charts/keycloak/Chart.yaml >/dev/null ||
      fail "charts/keycloak/Chart.yaml: appVersion is not $kc_tag, the tag of KEYCLOAK_IMAGE"
  fi
  while IFS='=' read -r key value; do
    repo="$(printf '%s' "${value%:*}" | sed 's/\./\\./g')"
    grep -rnoE "(^|[^A-Za-z0-9./_-])$repo:[A-Za-z0-9][A-Za-z0-9._-]*" charts/keycloak/values.yaml \
      docs/reference docs/explanation docs/tutorials >"$STATE/image-tags.txt" || true
    awk -F: -v want="${value##*:}" -v key="$key" \
      '$NF != want { print $1 ":" $2 " shows another tag than the default " key }' "$STATE/image-tags.txt"
  done >"$STATE/stale-tags.txt" <<EOF
$(grep -E '^[A-Z][A-Z0-9_]*_IMAGE=[^:]+:' config/defaults.env)
EOF
  if [ -s "$STATE/stale-tags.txt" ]; then
    cat "$STATE/stale-tags.txt" >&2
    fail "image tags differ from config/defaults.env"
  fi
  # ... and every make target in the make target reference.
  # shellcheck disable=SC2013  # one word per line
  for target in $(sed -n 's/^\([a-z][a-z0-9-]*\):.*## .*/\1/p' Makefile); do
    grep -E -q "\`make $target(\`| )" docs/reference/make-targets.md || fail "make $target is missing in docs/reference/make-targets.md"
  done
fi

if [ "$failed" -gt 0 ]; then
  die "$failed check(s) failed"
fi
ok "all checks passed"
