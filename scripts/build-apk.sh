#!/usr/bin/env bash
set -euo pipefail

automation_dir=$(cd "$(dirname "$0")/.." && pwd)
source_dir=$(realpath "$1")
sdk_dir=$(realpath "$2")
out=$(realpath -m "$3")
bash -n "$source_dir/qosify-luci.sh"
cd "$sdk_dir"
mkdir -p package/luci-app-qosify "$out"
git -C "$source_dir" archive HEAD | tar -xf - -C package/luci-app-qosify
python3 "$automation_dir/scripts/i18n.py" brand-installer package/luci-app-qosify/qosify-luci.sh
python3 "$automation_dir/scripts/i18n.py" bundle-makefile package/luci-app-qosify/Makefile
python3 "$automation_dir/scripts/i18n.py" bump-makefile package/luci-app-qosify/Makefile "$automation_dir/po/zh_Hans/release-offset"
# OpenWrt evaluates the recipe twice. Preserve the shell's staging-root
# variable through both make expansions without altering the upstream mirror.
fix="$automation_dir/patches/stage-under-build-root.patch"
(
  cd package/luci-app-qosify
  if git apply --check "$fix"; then
    git apply "$fix"
  elif grep -Fq 'MENU_DIR=$(PKG_BUILD_DIR)/root/usr/share/luci/menu.d;' Makefile; then
    # Newer upstream recipes use direct staging paths.
    :
  elif ! git apply --reverse --check "$fix"; then
    echo '::error::Upstream Build/Compile changed; review the staging-root patch.'
    exit 1
  fi
)
./scripts/feeds update -a
./scripts/feeds install luci-base qosify
# Use the SDK's LuCI host compiler and standard zh-cn catalog naming.
make -C feeds/luci/modules/luci-base/src po2lmo
catalog="$automation_dir/po/zh_Hans/qosify.po"
msgfmt --check-format -o /dev/null "$catalog"
lmo="$sdk_dir/package/luci-app-qosify/qosify.zh-cn.lmo"
feeds/luci/modules/luci-base/src/po2lmo "$catalog" "$lmo"
test -s "$lmo"
cp -- "$automation_dir/scripts/register-zh-cn.sh" package/luci-app-qosify/register-zh-cn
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
# Inspect the actual APK, not only the Makefile's staging tree. apk extract
# does not run install scripts. The package is verified after release signing.
check=$(mktemp -d)
trap 'rm -rf -- "$check"' EXIT
staging_dir/host/bin/apk --allow-untrusted extract --no-chown --destination "$check" "${packages[0]}"
cmp "$lmo" "$check/usr/lib/lua/luci/i18n/qosify.zh-cn.lmo"
cmp "$automation_dir/scripts/register-zh-cn.sh" "$check/etc/uci-defaults/40-qosify-zh-cn"
bash "$automation_dir/scripts/check-i18n.sh" "$catalog" "$check"
cp -- "${packages[0]}" "$out/"
