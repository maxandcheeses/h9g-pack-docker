#!/usr/bin/env bash
# compose status (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
echo "Compose file: $FILE${OVERRIDE:+ (and $OVERRIDE)}"
ssh_run "$(compose ps -a)"
