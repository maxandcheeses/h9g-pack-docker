#!/usr/bin/env bash
# compose down (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
h9g_change "Stop and remove '$STACK' (volumes and files are kept)" "$(compose down)"
ok "'$STACK' is down"
