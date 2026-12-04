#!/usr/bin/env bash
# Build the Cobalt engine for webOS from source. Run on the Mac:
#
#   lt/build-engine.sh [gold|devel]
#
# gold  = release build (no debug logging), the one to use day to day
# devel = same engine with full logging, for diagnosing problems on the TV
#
# The first run downloads the webOS toolchain and the Cobalt sources and takes
# one to two hours. Later runs reuse the Docker volume and only rebuild what
# changed. The result lands in output/engine-<type>.tar.xz.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

build_type="${1:-gold}"
case "$build_type" in
  gold | devel) ;;
  *)
    echo "Usage: lt/build-engine.sh [gold|devel]" >&2
    exit 64
    ;;
esac

lt_require_docker
lt_build_builder_image
mkdir -p "$lt_repo_root/output"
log="$lt_repo_root/output/engine-$build_type-build.log"
echo "Building the $build_type engine. Progress: output/engine-$build_type-status.txt, full log: output/engine-$build_type-build.log"
# The compiler output runs to tens of megabytes, so it goes to a file.
if lt_run_in_builder pipeline-engine.sh \
  "COBALT_BUILD_TYPE=$build_type" \
  "NINJA_PARALLEL=${NINJA_PARALLEL:-6}" > "$log" 2>&1; then
  echo "Engine build finished: output/engine-$build_type.tar.xz"
else
  code=$?
  echo "Engine build FAILED (exit $code). Last lines of the log:" >&2
  tail -n 40 "$log" >&2
  exit "$code"
fi
