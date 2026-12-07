#!/usr/bin/env bash
set -euo pipefail

sdk_dir=$1
name=immortalwrt-sdk-25.12.2-x86-64_gcc-14.3.0_musl.Linux-x86_64.tar.zst
sha=4d4631f134c2f27215a91aa7ef5bf9a01ea96c2450d3b8a5c38048c32462ac60
archive=$(mktemp)
trap 'rm -f -- "$archive"' EXIT
curl --proto '=https' --proto-redir '=https' -fLsS --retry 3 --connect-timeout 20 --max-time 480 \
  "https://downloads.immortalwrt.org/releases/25.12.2/targets/x86/64/$name" -o "$archive"
printf '%s  %s\n' "$sha" "$archive" | sha256sum --check
mkdir -p "$sdk_dir"
tar --zstd -xf "$archive" -C "$sdk_dir" --strip-components=1
