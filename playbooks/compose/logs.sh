#!/usr/bin/env bash
# compose logs (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
if [ "${H9G_IN_FOLLOW:-0}" = 1 ]; then
  info "Following; Ctrl-C to stop."
  on_interrupt_return ssh_run "$(compose logs --tail "${H9G_IN_LINES:-100}" -f)" || true
else
  ssh_run "$(compose logs --tail "${H9G_IN_LINES:-100}")"
fi
