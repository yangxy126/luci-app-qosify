#!/usr/bin/env bash
set -euo pipefail

# Fail the weekly build if new or changed LuCI messages lack a translation.
catalog=$1
root=$2
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 - "$root" > "$work/metadata.js" <<'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
for part in ('luci/menu.d', 'rpcd/acl.d'):
    path = root / 'usr/share' / part / 'luci-app-qosify.json'
    for entry in json.loads(path.read_text(encoding='utf-8')).values():
        for key in ('title', 'description'):
            if isinstance(entry.get(key), str):
                print('_(' + json.dumps(entry[key], ensure_ascii=False) + ');')
PY
LC_ALL=C.UTF-8 xgettext --language=JavaScript --from-code=UTF-8 \
  --keyword= --keyword=_:1 --keyword=N_:2,3 --no-location --output="$work/qosify.pot" \
  "$root/www/luci-static/resources/view/qosify/main.js" \
  "$root/www/luci-static/resources/view/status/include/75_qosify.js" \
  "$work/metadata.js"
msgcmp --no-fuzzy-matching "$catalog" "$work/qosify.pot"
