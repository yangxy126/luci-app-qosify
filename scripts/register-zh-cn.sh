#!/bin/sh
# Add the language choice without changing the user's selected language.
[ -n "$(uci -q get luci.languages.zh_cn)" ] && exit 0
uci set luci.languages.zh_cn='简体中文 (Simplified Chinese)' && uci commit luci
