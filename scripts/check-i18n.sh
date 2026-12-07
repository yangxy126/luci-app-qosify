#!/usr/bin/env bash
set -euo pipefail
python3 "$(dirname "$0")/i18n.py" check-apk "$2" "$1"
