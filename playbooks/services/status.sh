#!/usr/bin/env bash
# services status (playbook.json says what it takes): its containers.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_service
echo "Service '$SERVICE' of '$STACK' ($FILE${OVERRIDE:+ and $(basename "$OVERRIDE")})"
ssh_run "$(compose ps -a "'$SERVICE'")"
