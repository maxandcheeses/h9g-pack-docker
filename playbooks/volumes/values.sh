#!/usr/bin/env bash
# volumes values (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
fetch "$(dk3_target volume)"
edit3_values volume "${VOL_ARGS[@]}"
