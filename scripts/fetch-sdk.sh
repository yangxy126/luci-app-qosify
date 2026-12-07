#!/usr/bin/env bash
set -euo pipefail

sdk_dir=$1
archive=$(realpath -m "$2")
name=immortalwrt-sdk-25.12.2-x86-64_gcc-14.3.0_musl.Linux-x86_64.tar.zst
sha=4d4631f134c2f27215a91aa7ef5bf9a01ea96c2450d3b8a5c38048c32462ac60
path="releases/25.12.2/targets/x86/64/$name"
verify() { printf '%s  %s\n' "$sha" "$1" | sha256sum --check; }
if ! { [[ -s $archive ]] && verify "$archive"; }; then
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  aria2c --dir="$tmp" --out="$name" --file-allocation=none --summary-interval=20 \
    --check-integrity=true --checksum="sha-256=$sha" --uri-selector=adaptive \
    --max-connection-per-server=6 --split=12 --min-split-size=8M \
    --connect-timeout=15 --timeout=45 --max-tries=4 \
    "https://mirrors.nju.edu.cn/immortalwrt/$path" \
    "https://mirrors.zju.edu.cn/immortalwrt/$path" \
    "https://downloads.immortalwrt.org/$path"
  verify "$tmp/$name"
  mv -f -- "$tmp/$name" "$archive"
fi
mkdir -p "$sdk_dir"
tar --zstd -xf "$archive" -C "$sdk_dir" --strip-components=1
