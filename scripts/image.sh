#!/usr/bin/env bash
# Turn a Keycloak source tree into an image the cluster can run:
#   build | image | patch | resolve | release | current
# shellcheck source=scripts/lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

SRC="$(abspath "$KEYCLOAK_SRC")"
BUILD="$STATE/build"

require_src() {
  if [ ! -f "$SRC/pom.xml" ] || [ ! -d "$SRC/quarkus" ]; then
    die "no Keycloak source tree at $SRC (set KEYCLOAK_SRC)"
  fi
}

# base_image - the image to run before overlays are applied.
base_image() {
  if [ -n "$KEYCLOAK_IMAGE_EXPLICIT" ]; then
    printf '%s\n' "$KEYCLOAK_IMAGE_EXPLICIT"
  elif [ -f "$STATE/image" ]; then
    cat "$STATE/image"
  else
    printf '%s\n' "$KEYCLOAK_IMAGE"
  fi
}

# unpatched REF - REF without the -patch-<timestamp> that kc-patch appends. Only that
# suffix is cut: a branch name, and with it the tag, may contain "-patch-" as well.
unpatched() { printf '%s\n' "${1%-patch-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]}"; }

# find_dist - path of the newest distribution archive in the source tree, if any.
# target/ can hold archives of several versions (a release branch, then main).
find_dist() {
  # shellcheck disable=SC2012  # file names come from the build, no odd characters
  ls -t "$SRC"/quarkus/dist/target/keycloak-*.tar.gz 2>/dev/null | awk 'NR == 1' || true
}

source_tag() {
  local branch sha tag
  branch="$(git -C "$SRC" rev-parse --abbrev-ref HEAD 2>/dev/null || echo src)"
  [ "$branch" = HEAD ] && branch=detached
  sha="$(git -C "$SRC" rev-parse --short=10 HEAD 2>/dev/null || echo nogit)"
  # A tag ends at 128 characters; -dirty-<timestamp> and -patch-<timestamp> add up to 42.
  tag="$(printf '%s' "$branch" | tr -c 'A-Za-z0-9_.\n-' '-' | cut -c1-70)-$sha"
  if [ -n "$(git -C "$SRC" status --porcelain 2>/dev/null | awk 'NR == 1')" ]; then
    tag="$tag-dirty-$(date +%Y%m%d%H%M%S)"
  fi
  printf '%s\n' "$tag"
}

# The source tree as a physical path, so that ../keycloak and /…/keycloak compare equal.
src_path() { (cd "$SRC" && pwd -P); }

mvn_in_src() {
  need java
  local fallback='' repo='' settings='' nested="${MAVEN_ARGS:-}"
  # Builds install Keycloak's 999.0.0-SNAPSHOT artifacts. Keep them in kindcloak's own
  # repository, so other projects on this machine never pick up a pull request's JARs;
  # MAVEN_REPO_FALLBACK serves as a read-only fallback (Maven 3.9+), which saves downloads.
  if [ -n "$MAVEN_REPO" ]; then
    if [ -n "$MAVEN_REPO_FALLBACK" ]; then
      fallback="$(abspath "$MAVEN_REPO_FALLBACK")"
      if [ -d "$fallback" ]; then
        set -- "-Dmaven.repo.local.tail=$fallback" "$@"
        nested="$nested -Dmaven.repo.local.tail=$fallback"
      fi
    fi
    # The default is a directory of the lab's state, so two labs never mix their builds.
    case "$MAVEN_REPO" in
      .kindcloak/maven) repo="$STATE/maven" ;;
      *) repo="$(abspath "$MAVEN_REPO")" ;;
    esac
    set -- "-Dmaven.repo.local=$repo" "$@"
    nested="$nested -Dmaven.repo.local=$repo"
  fi
  # Maven reads ~/.m2/settings.xml by itself, and with it the repositories of other
  # projects, which may publish Keycloak snapshots of their own.
  if [ -n "$MAVEN_SETTINGS" ]; then
    settings="$(abspath "$MAVEN_SETTINGS")"
    [ -f "$settings" ] || die "MAVEN_SETTINGS: no file at $settings"
    set -- -s "$settings" "$@"
    nested="$nested -s $settings"
  fi
  # Keycloak's build starts a second Maven by itself (quarkus/dist/check-dev-dependencies.sh),
  # which knows nothing of the arguments above. MAVEN_ARGS (Maven 3.9+) hands them on. Maven
  # splits it at spaces, so a path with a space cannot go this way.
  case "$fallback$repo$settings" in
    *[[:space:]]*) nested="${MAVEN_ARGS:-}" ;;
  esac
  # Some generated files (e.g. the admin client's openapi.json) contain
  # localised messages. Build in English so the source tree stays clean.
  (cd "$SRC" && MAVEN_ARGS="$nested" \
    JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-} -Duser.language=en -Duser.country=US" ./mvnw "$@")
}

# KEYCLOAK_IMAGE on the command line or in the environment selects an image to run; the
# deploy step would pick it instead of the image just built.
refuse_explicit_image() {
  [ -z "$KEYCLOAK_IMAGE_EXPLICIT" ] ||
    die "KEYCLOAK_IMAGE is set ($KEYCLOAK_IMAGE_EXPLICIT) - it selects an image to run and cannot be combined with building one; unset it"
}

cmd_build() {
  refuse_explicit_image # before the build, not after it: 'make kc' ends in a deploy
  require_src
  info "Building the Keycloak distribution in $SRC (this takes a while the first time)"
  set -f # MVN_ARGS is split at spaces, but is not a list of file name patterns
  # shellcheck disable=SC2086  # MVN_ARGS is a list of arguments
  mvn_in_src -pl quarkus/deployment,quarkus/dist -am -DskipTests -DskipProtoLock=true install $MVN_ARGS
  set +f
  ok "distribution: $(find_dist)"
}

cmd_image() {
  refuse_explicit_image
  require_src
  need "$CONTAINER_ENGINE"
  local dist context tag image
  dist="$(find_dist)"
  [ -n "$dist" ] || die "no distribution in $SRC/quarkus/dist/target - run 'make kc-build' first"

  # The image is built with the Dockerfile of the very source tree under test.
  context="$BUILD/keycloak"
  rm -rf "$context"
  mkdir -p "$context"
  cp "$dist" "$context/"
  cp "$SRC/quarkus/container/Dockerfile" "$SRC/quarkus/container/ubi-null.sh" "$context/"

  tag="$(source_tag)"
  image="kindcloak/keycloak:$tag"
  info "Building $image from $(basename "$dist")"
  "$CONTAINER_ENGINE" build \
    --build-arg "KEYCLOAK_DIST=$(basename "$dist")" \
    -t "$image" "$context"
  printf '%s\n' "$image" >"$STATE/image"
  # Remember the source tree, so that kc-patch can refuse JARs from a different one.
  printf '%s\n%s\n' "$image" "$(src_path)" >"$STATE/image-src"
  ok "image: $image"
}

# Layer freshly built module JARs over the current image - no full dist build.
cmd_patch() {
  refuse_explicit_image
  require_src
  need "$CONTAINER_ENGINE"
  [ -n "${MODULES:-}" ] || die "usage: make kc-patch MODULES=\"services [server-spi-private ...]\""
  local base context module jar count=0 image list built_from
  base="$(base_image)"
  is_local_image "$base" || die "kc-patch needs an image built from source first (run 'make kc')"
  # JARs from another source tree start, but break at run time in odd ways.
  if [ -f "$STATE/image-src" ] && [ "$(sed -n 1p "$STATE/image-src")" = "$(unpatched "$base")" ]; then
    built_from="$(sed -n 2p "$STATE/image-src")"
    [ "$built_from" = "$(src_path)" ] ||
      die "the current image was built from $built_from, not from $(src_path).
      Patch that tree:   make kc-patch MODULES=\"$MODULES\" KEYCLOAK_SRC=$built_from
      or build this one: make kc"
  else
    warn "cannot tell which source tree $base was built from; make sure it is $(src_path)"
  fi

  list="$(printf '%s' "$MODULES" | tr ' ' ',')"
  info "Rebuilding module(s): $MODULES"
  # "package" is enough: the JARs are taken from target/, nothing is installed. The other
  # modules come from MAVEN_REPO, where 'make kc-build' installed them.
  mvn_in_src -pl "$list" -DskipTests package

  context="$BUILD/patch"
  rm -rf "$context"
  mkdir -p "$context/jars"
  for module in $MODULES; do
    for jar in "$SRC/$module"/target/*.jar; do
      case "$jar" in *-sources.jar | *-tests.jar | *-javadoc.jar | *'*.jar') continue ;; esac
      # In the distribution every Keycloak JAR is named org.keycloak.<artifact>-<version>.jar
      cp "$jar" "$context/jars/org.keycloak.$(basename "$jar")"
      count=$((count + 1))
    done
  done
  [ "$count" -gt 0 ] || die "no JARs found for module(s): $MODULES"

  cat >"$context/Dockerfile" <<EOF
FROM $base
COPY --chown=1000:0 jars/ /opt/keycloak/lib/lib/main/
EOF
  image="$(unpatched "$base")-patch-$(date +%Y%m%d%H%M%S)"
  info "Building $image ($count patched JAR(s))"
  "$CONTAINER_ENGINE" build -t "$image" "$context"
  printf '%s\n' "$image" >"$STATE/image"
  ok "image: $image"
}

# Collect overlay content: overlays/ of this repository plus scenario hooks.
stage_overlay() {
  local stage="$1" dir
  rm -rf "$stage"
  mkdir -p "$stage/providers" "$stage/themes" "$stage/data" "$stage/extra"
  for dir in providers themes data; do
    if [ -d "$ROOT/overlays/$dir" ]; then
      # -L: a link to a JAR elsewhere on the disk counts as that JAR.
      cp -RL "$ROOT/overlays/$dir/." "$stage/$dir/"
    fi
  done
  find "$stage" \( -name '.gitkeep' -o -name 'README.md' -o -name '.DS_Store' \) -type f -exec rm -f {} +
  # Hooks receive the staging directory; their output must not end up on stdout.
  run_hooks overlay "$stage" >&2
}

# resolve - prints the image the cluster should run, building the overlay
# image and loading local images into the cluster when needed.
cmd_resolve() {
  local base image stage count id hash
  base="$(base_image)"
  image="$base"
  stage="$BUILD/overlay"
  stage_overlay "$stage"
  count="$(find "$stage" -type f | wc -l | tr -d ' ')"

  if [ "$count" -gt 0 ]; then
    need "$CONTAINER_ENGINE"
    if ! is_local_image "$base" && is_moving_tag "$base"; then
      # Without an overlay the cluster pulls a moving tag itself. The overlay image is
      # built here and never pulled, so the tag is refreshed here: its id is part of the
      # overlay's name, and a newer build of the tag gives a new overlay image.
      info "Pulling $base (a moving tag under an overlay)"
      "$CONTAINER_ENGINE" pull --quiet "$base" >/dev/null 2>&1 ||
        warn "could not pull $base - using the copy in the local image store, if there is one"
    fi
    "$CONTAINER_ENGINE" image inspect "$base" >/dev/null 2>&1 || "$CONTAINER_ENGINE" pull "$base" >&2
    id="$("$CONTAINER_ENGINE" image inspect -f '{{.Id}}' "$base")"
    hash="$( (
      printf '%s\n' "$id"
      cd "$stage" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do
        printf '%s ' "$f"
        sha256_stdin <"$f"
      done
    ) | sha256_stdin | cut -c1-12)"
    image="kindcloak/keycloak-overlay:$hash"
    if ! "$CONTAINER_ENGINE" image inspect "$image" >/dev/null 2>&1; then
      info "Building overlay image $image ($count file(s) on top of $base)"
      cat >"$stage/Dockerfile" <<EOF
FROM $base
COPY --chown=1000:0 providers/ /opt/keycloak/providers/
COPY --chown=1000:0 themes/ /opt/keycloak/themes/
COPY --chown=1000:0 data/ /opt/keycloak/data/
COPY --chown=1000:0 extra/ /opt/keycloak/
EOF
      "$CONTAINER_ENGINE" build --quiet -t "$image" "$stage" >/dev/null
    fi
  fi

  if is_local_image "$image"; then
    "$CONTAINER_ENGINE" image inspect "$image" >/dev/null 2>&1 ||
      die "image $image is not in the local image store - run 'make kc-image' (or 'make kc-release' to go back to $KEYCLOAK_IMAGE)"
    load_image "$image"
  fi
  [ -n "$KEYCLOAK_IMAGE_EXPLICIT" ] && printf '%s\n' "$KEYCLOAK_IMAGE_EXPLICIT" >"$STATE/image"
  printf '%s\n' "$image"
}

cmd_release() {
  rm -f "$STATE/image" "$STATE/image-src"
  ok "next deploy uses $(base_image)"
}

case "${1:-}" in
  build) cmd_build ;;
  image) cmd_image ;;
  patch) cmd_patch ;;
  resolve) cmd_resolve ;;
  release) cmd_release ;;
  current) base_image ;;
  *) die "usage: $0 build|image|patch|resolve|release|current" ;;
esac
