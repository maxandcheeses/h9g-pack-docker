#!/usr/bin/env bash
# compose show (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
step "$FILE"
ssh_run "cat '$FILE'"
if [ -n "$OVERRIDE" ]; then
  step "$OVERRIDE"
  ssh_run "cat '$OVERRIDE'"
fi
