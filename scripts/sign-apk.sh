#!/usr/bin/env bash
set -euo pipefail

apk=$1
input=$2
out=$3
public_key=$(dirname "$0")/../keys/openwrt-apk-20261207.pub.pem
umask 077
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/keys" "$out"
shopt -s nullglob
packages=("$input"/*.apk)
[[ ${#packages[@]} == 1 && -s ${packages[0]} ]]
name=${packages[0]##*/}
[[ $name =~ ^luci-app-qosify-([0-9]+(\.[0-9]+)*-r[0-9]+)\.apk$ ]]
version=${BASH_REMATCH[1]}
: "${OPENWRT_APK_SIGNING_KEY_20261207:?Set the APK signing secret}"
printf '%s\n' "$OPENWRT_APK_SIGNING_KEY_20261207" > "$work/private.pem"
unset OPENWRT_APK_SIGNING_KEY_20261207
openssl pkey -in "$work/private.pem" -pubout | cmp - "$public_key"
cp -- "$public_key" "$work/keys/"
cp -- "${packages[0]}" "$work/$name"
"$apk" --allow-untrusted adbsign --reset-signatures --sign-key "$work/private.pem" "$work/$name"
rm -f -- "$work/private.pem"
"$apk" --keys-dir "$work/keys" verify -v "$work/$name"
"$apk" --keys-dir "$work/keys" adbdump --format json "$work/$name" |
  jq -e --arg version "$version" '.info | .name == "luci-app-qosify" and .arch == "noarch" and .version == $version'
mv -- "$work/$name" "$out/"
printf 'version=%s\n' "$version" >> "${GITHUB_OUTPUT:?}"
