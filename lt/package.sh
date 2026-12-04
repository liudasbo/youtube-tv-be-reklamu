#!/usr/bin/env bash
# Pack the app into an installable IPK. Run on the Mac:
#
#   lt/package.sh [gold|devel]
#
# Takes a few minutes. It rebuilds the ad-filter scripts and applies the name,
# id and icons from lt/identity.json and lt/assets, so changes to those or to
# webapp/ only need this step, not a new engine build. The result lands in
# output/<id>_<version>_arm.ipk.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

build_type="${1:-gold}"
case "$build_type" in
  gold | devel) ;;
  *)
    echo "Usage: lt/package.sh [gold|devel]" >&2
    exit 64
    ;;
esac

lt_require_docker
lt_build_builder_image
lt_run_in_builder pipeline-package.sh "COBALT_BUILD_TYPE=$build_type"
