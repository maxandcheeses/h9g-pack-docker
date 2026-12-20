#!/usr/bin/env bash
# services logs (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_service
# --since (checked by its pattern: 5m, 1h, all) and --timestamps: docker compose's own.
opts=$(dk_log_opts "${H9G_IN_SINCE:-}" "${H9G_IN_TIMESTAMPS:-0}" "${H9G_IN_LINES:-100}")
if [ "${H9G_IN_FOLLOW:-0}" = 1 ]; then
  info "Following; Ctrl-C to stop."
  on_interrupt_return ssh_run "$(compose logs "$opts" -f "'$SERVICE'")" || true
else
  ssh_run "$(compose logs "$opts" "'$SERVICE'")"
fi
