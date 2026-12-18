#!/usr/bin/env bash
# containers logs (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
if [ "${H9G_IN_FOLLOW:-0}" = 1 ]; then
  info "Following; Ctrl-C to stop."
  on_interrupt_return ssh_run "docker logs --tail 20 -f '$NAME'" || true
else
  ssh_run "docker logs --tail ${H9G_IN_LINES:-100} '$NAME'"
fi
