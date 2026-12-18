#!/usr/bin/env bash
# containers values (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_fetch "$NAME"
edit3_values container "${DK_ARGS[@]}"
