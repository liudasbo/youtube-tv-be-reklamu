#!/usr/bin/env bash
# Runs inside the builder container (see lt/build-engine.sh). Mirrors the steps
# of .github/workflows/build-starterless-cobalt.yml so the upstream scripts run
# unmodified, with two deliberate differences: nothing is pruned from Docker
# (this is a personal machine, not a throwaway CI runner), and finished steps
# are skipped on later runs.
set -euo pipefail

work="${YTLT_WORK:?YTLT_WORK must point at the build volume}"
repo="$work/repo"
cobalt_ref="${COBALT_REF:-23.lts.6}"
sdk_tag="${SDK_TAG:-webos-a38c582}"
sdk_tar="arm-webos-linux-gnueabi_sdk-buildroot-x86_64.tar.gz"
sdk_marker="/sdk/arm-webos-linux-gnueabi_sdk-buildroot/share/buildroot/toolchainfile.cmake"

export WEBOS_LINUX_SDK_VOLUME="${WEBOS_LINUX_SDK_VOLUME:-ytlt-webos-sdk}"
export COBALT_SOURCE_DIR="$repo/workdir/cobalt-source"
export SDL2_BUNDLE_DIR="$repo/workdir/deps/SDL2-2.30.12-webos-abi"
export COBALT_BUILD_TYPE="${COBALT_BUILD_TYPE:-gold}"
export NINJA_PARALLEL="${NINJA_PARALLEL:-6}"
export COBALT_BUILD_LOG="$repo/output/cobalt-$COBALT_BUILD_TYPE.log"
export DOCKER_DEFAULT_PLATFORM=linux/amd64

status_file="/out/engine-${COBALT_BUILD_TYPE}-status.txt"
: > "$status_file"
step() {
  printf '\n===== [%s] %s =====\n' "$(date +%H:%M:%S)" "$*"
  printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*" >> "$status_file"
}
trap 'code=$?; if [[ $code -ne 0 ]]; then printf "[%s] FAILED (exit %s)\n" "$(date +%H:%M:%S)" "$code" >> "$status_file"; fi' EXIT

step "Sync project sources into the build volume"
mkdir -p "$repo"
rsync -a --delete \
  --exclude /workdir --exclude /output --exclude /node_modules \
  --exclude /webapp/node_modules --exclude /webapp/output --exclude .DS_Store \
  /src/ "$repo/"
git config --global --add safe.directory '*'
cd "$repo"
echo "Project commit: $(git rev-parse --short=12 HEAD) ($(git rev-parse --abbrev-ref HEAD))"

step "webOS ARM toolchain ($sdk_tag)"
if docker volume inspect "$WEBOS_LINUX_SDK_VOLUME" >/dev/null 2>&1 \
  && docker run --rm -v "$WEBOS_LINUX_SDK_VOLUME:/sdk:ro" ubuntu:24.04 test -f "$sdk_marker"; then
  echo "Toolchain volume is ready: $WEBOS_LINUX_SDK_VOLUME"
else
  mkdir -p "$work/downloads"
  if [[ ! -s "$work/downloads/$sdk_tar" ]]; then
    curl -fL --retry 3 --retry-delay 5 -o "$work/downloads/$sdk_tar.part" \
      "https://github.com/openlgtv/buildroot-nc4/releases/download/$sdk_tag/$sdk_tar"
    mv "$work/downloads/$sdk_tar.part" "$work/downloads/$sdk_tar"
  fi
  docker volume rm -f "$WEBOS_LINUX_SDK_VOLUME" >/dev/null 2>&1 || true
  docker volume create "$WEBOS_LINUX_SDK_VOLUME" >/dev/null
  docker run --rm -v "$WEBOS_LINUX_SDK_VOLUME:/sdk" -v "$work/downloads:/input:ro" ubuntu:24.04 bash -lc '
    set -euo pipefail
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends ca-certificates file findutils gzip sed tar
    tar -xzf /input/'"$sdk_tar"' -C /sdk
    /sdk/arm-webos-linux-gnueabi_sdk-buildroot/relocate-sdk.sh
    rm -f /sdk/arm-webos-linux-gnueabi_sdk-buildroot/bin/wayland-scanner
    test -f '"$sdk_marker"'
  '
fi

step "Cobalt sources ($cobalt_ref)"
if [[ -d "$COBALT_SOURCE_DIR/.git" ]] \
  && git -C "$COBALT_SOURCE_DIR" rev-parse --verify --quiet "refs/tags/$cobalt_ref^{commit}" >/dev/null \
  && [[ "$(git -C "$COBALT_SOURCE_DIR" rev-parse HEAD)" == "$(git -C "$COBALT_SOURCE_DIR" rev-parse "refs/tags/$cobalt_ref^{commit}")" ]]; then
  echo "Cobalt checkout is ready: $(git -C "$COBALT_SOURCE_DIR" rev-parse --short=12 HEAD)"
else
  rm -rf "$COBALT_SOURCE_DIR"
  mkdir -p "$COBALT_SOURCE_DIR"
  git -C "$COBALT_SOURCE_DIR" init -q
  git -C "$COBALT_SOURCE_DIR" remote add origin https://github.com/youtube/cobalt.git
  git -C "$COBALT_SOURCE_DIR" fetch --depth 1 origin "refs/tags/$cobalt_ref:refs/tags/$cobalt_ref"
  git -C "$COBALT_SOURCE_DIR" checkout -q --detach "$cobalt_ref"
  echo "Checked out Cobalt $(git -C "$COBALT_SOURCE_DIR" rev-parse --short=12 HEAD)"
fi

step "Cobalt build image"
if docker image inspect cobalt-build-evergreen:latest >/dev/null 2>&1 \
  && docker run --rm cobalt-build-evergreen:latest sh -c 'command -v cmake >/dev/null && command -v gawk >/dev/null && command -v wayland-scanner >/dev/null'; then
  echo "Build image is ready: cobalt-build-evergreen:latest"
else
  # Cobalt 23 ships Docker definitions for Debian 10, which has moved to the
  # archive mirrors. Same adjustments as the upstream CI workflow.
  perl -0pi -e 's/^(\s*)<<: \*common-definitions\n\1<<: \*build-volumes/$1<<: [*common-definitions, *build-volumes]/mg' "$COBALT_SOURCE_DIR/docker-compose.yml"
  sed -i 's#FROM ${BASE_OS:-gcr.io/cloud-marketplace-containers/google/debian10}:${BASE_OS_TAG:-latest}#FROM ${BASE_OS:-debian}:${BASE_OS_TAG:-10-slim}#' "$COBALT_SOURCE_DIR/docker/linux/base/Dockerfile"
  grep -q 'archive.debian.org/debian-security' "$COBALT_SOURCE_DIR/docker/linux/base/Dockerfile" || perl -0pi -e 's{ENV PYTHONUNBUFFERED 1\n}{ENV PYTHONUNBUFFERED 1\n\nRUN sed -i -e "s|http://security.debian.org/debian-security|http://archive.debian.org/debian-security|" -e "s|http://deb.debian.org/debian|http://archive.debian.org/debian|" -e "s|http://httpredir.debian.org/debian|http://archive.debian.org/debian|" -e "s|deb http://archive.debian.org/debian buster-updates|# deb http://archive.debian.org/debian buster-updates|" /etc/apt/sources.list && printf "%s\\\\n" "Acquire::Check-Valid-Until false;" > /etc/apt/apt.conf.d/99archive\n}' "$COBALT_SOURCE_DIR/docker/linux/base/Dockerfile"
  perl -0pi -e 's/&& \. \/tmp\/install\.sh/&& bash \/tmp\/install.sh/g; s/nvm install --lts \$\{LTS_VERSION\}/nvm install 16/g; s/nvm alias default \$\{LTS_VERSION\}\/\*/nvm alias default 16\/*/g' "$COBALT_SOURCE_DIR/docker/linux/base/build/Dockerfile"

  (
    cd "$COBALT_SOURCE_DIR"
    docker compose build base
    docker compose build build-base
    docker compose build build-evergreen
  )
  docker image inspect cobalt-build-evergreen:latest >/dev/null

  docker build -t cobalt-build-evergreen:latest - <<'EOF'
FROM cobalt-build-evergreen:latest
RUN apt update -qqy && apt install -qqy --no-install-recommends cmake gawk libwayland-bin && /opt/clean-after-apt.sh
EOF
fi
# The edits above only serve the image build. Put the Cobalt tree back as
# checked out, also after an earlier run that stopped half way.
git -C "$COBALT_SOURCE_DIR" restore --source=HEAD --worktree -- docker-compose.yml docker/linux/base/Dockerfile docker/linux/base/build/Dockerfile
git -C "$COBALT_SOURCE_DIR" diff --quiet -- docker-compose.yml docker/linux/base/Dockerfile docker/linux/base/build/Dockerfile

step "SDL for webOS"
bash scripts/build-sdl-webos-docker.sh

step "Cobalt engine ($COBALT_BUILD_TYPE, $NINJA_PARALLEL parallel jobs) - the long part"
mkdir -p output
bash scripts/build-starterless-cobalt-docker.sh

step "Engine archive"
build_dir="$COBALT_SOURCE_DIR/out/webos-arm-sbversion-13_${COBALT_BUILD_TYPE}"
test -x "$build_dir/cobalt"
test -d "$build_dir/content"
archive="/out/engine-${COBALT_BUILD_TYPE}.tar.xz"
tar -C "$build_dir" -cJf "$archive.part" cobalt content lib/libfdk-aac.so lib/fdk-aac-build.txt
mv "$archive.part" "$archive"
{
  echo "project_commit=$(git rev-parse HEAD)"
  echo "cobalt_ref=$cobalt_ref"
  echo "cobalt_commit=$(git -C "$COBALT_SOURCE_DIR" rev-parse HEAD)"
  echo "starboard_api=13"
  echo "build_type=$COBALT_BUILD_TYPE"
  echo "sdk_tag=$sdk_tag"
  echo "built_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "sha256=$(sha256sum "$archive" | awk '{print $1}')"
} > "/out/engine-${COBALT_BUILD_TYPE}.txt"
cp -f "$COBALT_BUILD_LOG" "/out/cobalt-${COBALT_BUILD_TYPE}.log" 2>/dev/null || true
ls -la "$archive"
cat "/out/engine-${COBALT_BUILD_TYPE}.txt"
step "Engine build finished"
