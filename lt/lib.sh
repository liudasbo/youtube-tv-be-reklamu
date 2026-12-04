#!/usr/bin/env bash
# Shared settings for the local (macOS + Docker Desktop) build of this project.
# Sourced by the lt/*.sh entry points that run on the Mac.

set -euo pipefail

lt_repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# All heavy build trees (Cobalt sources, object files) live in this Docker
# volume, on the Linux VM's own case-sensitive filesystem. The volume is mounted
# into the builder container at the very path the Docker daemon sees it under,
# so the upstream scripts can pass their paths straight to `docker run -v`.
lt_work_volume="${YTLT_WORK_VOLUME:-ytlt-work}"
lt_work_path="/var/lib/docker/volumes/$lt_work_volume/_data"
lt_sdk_volume="${YTLT_SDK_VOLUME:-ytlt-webos-sdk}"
lt_builder_image="ytlt-builder:latest"

lt_require_docker() {
  if ! docker info >/dev/null 2>&1; then
    echo "Docker is not running. Start Docker Desktop and run this again." >&2
    exit 2
  fi
}

lt_build_builder_image() {
  docker build --quiet --platform linux/amd64 -t "$lt_builder_image" "$lt_repo_root/lt/builder" >/dev/null
}

# lt_run_in_builder <script under lt/> [env assignments...]
lt_run_in_builder() {
  local script="$1"
  shift
  local env_args=()
  local assignment
  for assignment in "$@"; do
    env_args+=(-e "$assignment")
  done
  docker volume create "$lt_work_volume" >/dev/null
  mkdir -p "$lt_repo_root/output"
  docker run --rm --platform linux/amd64 \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v "$lt_work_volume:$lt_work_path" \
    -v "$lt_repo_root:/src:ro" \
    -v "$lt_repo_root/output:/out" \
    -e YTLT_WORK="$lt_work_path" \
    -e WEBOS_LINUX_SDK_VOLUME="$lt_sdk_volume" \
    ${env_args[@]+"${env_args[@]}"} \
    "$lt_builder_image" \
    bash "/src/lt/$script"
}
