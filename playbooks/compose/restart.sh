#!/usr/bin/env bash
# compose restart (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
h9g_change "Restart '$STACK'" "$(compose restart)"
ok "'$STACK' restarted"
