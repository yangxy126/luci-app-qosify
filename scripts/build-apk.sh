#!/usr/bin/env bash
set -euo pipefail

source_dir=$(realpath "$1")
sdk_dir=$(realpath "$2")
out=$(realpath -m "$3")
bash -n "$source_dir/qosify-luci.sh"
cd "$sdk_dir"
mkdir -p package/luci-app-qosify "$out"
cp -- "$source_dir/Makefile" "$source_dir/qosify-luci.sh" package/luci-app-qosify/
./scripts/feeds update -a
./scripts/feeds install luci-base qosify
cat > .config <<'EOF'
CONFIG_TARGET_x86=y
CONFIG_TARGET_x86_64=y
CONFIG_USE_APK=y
CONFIG_PACKAGE_luci-app-qosify=m
EOF
make defconfig
grep -qx 'CONFIG_USE_APK=y' .config
grep -qx 'CONFIG_PACKAGE_luci-app-qosify=m' .config
make -r -C package/luci-app-qosify TOPDIR="$PWD" INCLUDE_DIR="$PWD/include" compile V=s
mapfile -d '' -t packages < <(find bin/packages -type f -name 'luci-app-qosify-*.apk' -print0)
[[ ${#packages[@]} == 1 && -s ${packages[0]} ]]
cp -- "${packages[0]}" "$out/"
