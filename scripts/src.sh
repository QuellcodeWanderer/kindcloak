#!/usr/bin/env bash
# Check out a pull request into a kindcloak-owned clone: src.sh pr keycloak|provider <number>
# Prints the path of the checkout on stdout. Your own clones are never touched.
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

cmd_pr() {
  local what="${1:-}" pr="${2:-}" url dest fresh head last
  case "$what" in
    keycloak) url="$KEYCLOAK_REPO_URL" ;;
    provider) url="$PROVIDER_REPO_URL" ;;
    *) die "usage: $0 pr keycloak|provider <number>" ;;
  esac
  case "$pr" in '' | *[!0-9]*) die "PR must be a pull request number, e.g. PR=12345" ;; esac
  need git

  dest="$STATE/src/$what"
  fresh=0
  if [ ! -d "$dest/.git" ]; then
    info "Cloning $url (blobless, one-off)"
    mkdir -p "$STATE/src"
    git clone --quiet --filter=blob:none --no-checkout "$url" "$dest" >&2
    fresh=1
  elif [ -n "$(git -C "$dest" ls-files 2>/dev/null | awk 'NR == 1')" ] &&
    [ -n "$(git -C "$dest" status --porcelain 2>/dev/null | grep -v '^??' | awk 'NR == 1' || true)" ]; then
    # Switching pull requests must never silently eat experiments made here.
    # (A clone that was never checked out - the first run was interrupted - has an empty
    # index: git reports every file as deleted, but there is nothing to lose.)
    die "$dest has local modifications - commit them on a branch ('git switch -c <name>'), stash or discard them first"
  else
    # The clone has a detached HEAD: a commit made on top of the pull request is on no
    # branch, and checking out the next pull request would leave it to the garbage
    # collection. refs/kindcloak/checked-out is where the last checkout put HEAD.
    head="$(git -C "$dest" rev-parse -q --verify HEAD 2>/dev/null || true)"
    last="$(git -C "$dest" rev-parse -q --verify refs/kindcloak/checked-out 2>/dev/null || true)"
    if [ -n "$head" ] && [ -n "$last" ] && [ "$head" != "$last" ] &&
      [ -z "$(git -C "$dest" for-each-ref --count=1 --contains "$head")" ]; then
      die "$dest has commits that are on no branch - keep them first: git -C $dest switch -c <name>"
    fi
  fi
  # The clone keeps the repository it was made from; the setting may name another by now.
  if [ "$fresh" = 0 ] && [ "$(git -C "$dest" remote get-url origin 2>/dev/null || true)" != "$url" ]; then
    info "Pull requests now come from $url"
    git -C "$dest" remote set-url origin "$url"
  fi

  info "Fetching pull request #$pr"
  if ! git -C "$dest" fetch --quiet origin "pull/$pr/head" >&2; then
    [ "$fresh" = 1 ] && rm -rf "$dest"
    die "cannot fetch pull request #$pr from $url"
  fi
  git -C "$dest" checkout --quiet --detach FETCH_HEAD >&2
  git -C "$dest" update-ref refs/kindcloak/checked-out HEAD
  ok "#$pr is checked out at ${dest#"$ROOT"/} ($(git -C "$dest" log -1 --format='%h %s'))"
  printf '%s\n' "$dest"
}

case "${1:-}" in
  pr)
    shift
    cmd_pr "$@"
    ;;
  *) die "usage: $0 pr keycloak|provider <number>" ;;
esac
