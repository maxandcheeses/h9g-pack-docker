#!/usr/bin/env bash
# images values (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
fetch "$(image)"
edit3_values image "${IMG_ARGS[@]}"
