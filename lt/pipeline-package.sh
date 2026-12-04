#!/usr/bin/env bash
# Runs inside the builder container (see lt/package.sh). Builds the ad-filter
# scripts, applies our app identity and packs everything with the engine into
# an installable IPK. Mirrors .github/workflows/package-starterless-ipk.yml.
set -euo pipefail

work="${YTLT_WORK:?YTLT_WORK must point at the build volume}"
repo="$work/repo"
build_type="${COBALT_BUILD_TYPE:-gold}"
sdk_volume="${WEBOS_LINUX_SDK_VOLUME:-ytlt-webos-sdk}"
engine_dir="$repo/workdir/cobalt-source/out/webos-arm-sbversion-13_${build_type}"
engine_archive="/out/engine-${build_type}.tar.xz"
export DOCKER_DEFAULT_PLATFORM=linux/amd64

step() { printf '\n===== [%s] %s =====\n' "$(date +%H:%M:%S)" "$*"; }

step "Sync project sources into the build volume"
mkdir -p "$repo"
rsync -a --delete \
  --exclude /workdir --exclude /output --exclude /node_modules \
  --exclude /webapp/node_modules --exclude /webapp/output --exclude .DS_Store \
  /src/ "$repo/"
git config --global --add safe.directory '*'
cd "$repo"

step "Engine ($build_type)"
if [[ ! -x "$engine_dir/cobalt" || ! -d "$engine_dir/content" ]]; then
  # The build volume was cleaned up; fall back to the archived engine.
  if [[ ! -s "$engine_archive" ]]; then
    echo "No $build_type engine found. Run lt/build-engine.sh $build_type first." >&2
    exit 3
  fi
  engine_dir="$work/engine-$build_type"
  rm -rf "$engine_dir"
  mkdir -p "$engine_dir"
  tar -xJf "$engine_archive" -C "$engine_dir"
fi
test -x "$engine_dir/cobalt"
echo "Engine: $engine_dir/cobalt ($(stat -c %s "$engine_dir/cobalt") bytes)"

step "Ad-filter scripts (tests, then build)"
(
  cd webapp
  npm ci --no-audit --no-fund
  npm test
  npm run build -- --env production
  test -s output/adblockMain.js
  test -s output/adblockMain.css
  test -s output/adblockPreload.js
)

step "Packaging tools"
npm install --no-audit --no-fund
./node_modules/.bin/ares-package --version

step "ARM C++ runtime libraries from the toolchain"
runtime_libs="$repo/starterless-cobalt/lib"
mkdir -p "$runtime_libs"
rm -f "$runtime_libs/libstdc++.so.6" "$runtime_libs/libgcc_s.so.1" "$runtime_libs/libatomic.so.1"
docker run --rm -v "$sdk_volume:/sdk:ro" -v "$runtime_libs:/libs" ubuntu:24.04 bash -c '
  set -euo pipefail
  sysroot=/sdk/arm-webos-linux-gnueabi_sdk-buildroot/arm-webos-linux-gnueabi/sysroot
  for library in libstdc++.so.6 libgcc_s.so.1 libatomic.so.1; do
    found="$(find "$sysroot" -name "$library" -print -quit)"
    test -e "$found"
    cp -L "$found" "/libs/$library"
  done
'
ls -la "$runtime_libs"

step "App identity"
identity=/src/lt/identity.json
jq --slurpfile identity "$identity" '
  ($identity[0]) as $our
  | .id = $our.id
  | .title = $our.title
  | .vendor = $our.vendor
  | .version = $our.version
  | .iconColor = $our.iconColor
  | delpaths([$our.remove[] | [.]])
' starterless-cobalt/appinfo.json > starterless-cobalt/appinfo.json.tmp
mv starterless-cobalt/appinfo.json.tmp starterless-cobalt/appinfo.json
cp /src/lt/assets/icon.png assets/icon.png
cp /src/lt/assets/largeIcon.png assets/largeIcon.png
jq -c '{id, title, version}' starterless-cobalt/appinfo.json

step "Package"
package_out="$repo/output/ipk"
rm -rf "$package_out"
mkdir -p "$package_out"
COBALT_BUILD_DIR="$engine_dir" \
COBALT_RUNTIME_DIR="$runtime_libs" \
WEBAPP_OUTPUT_DIR="$repo/webapp/output" \
COBALT_PACKAGE_OUTPUT_DIR="$package_out" \
  bash scripts/package-starterless-cobalt.sh

package_path="$(find "$package_out" -maxdepth 1 -type f -name '*.ipk' -print -quit)"
test -s "$package_path"

step "Acceptance check"
python3 /src/lt/verify-ipk.py "$package_path"

suffix=""
[[ "$build_type" == "gold" ]] || suffix="-$build_type"
final="/out/$(basename "${package_path%.ipk}")${suffix}.ipk"
cp -f "$package_path" "$final"
sha256sum "$final" | awk '{print $1}' > "$final.sha256"
ls -la "$final"
step "Package finished: $(basename "$final")"
