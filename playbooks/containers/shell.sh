#!/usr/bin/env bash
# containers shell (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
[ "$STATUS" = running ] || h9g_refuse "$WHAT isn't running ($STATUS): start it first"
info "shell in $WHAT (exit or Ctrl-D to come back)"
ssh_shell "docker exec -it '$NAME' sh -c 'command -v bash >/dev/null && exec bash || exec sh'"
