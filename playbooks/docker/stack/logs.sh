#!/usr/bin/env bash
# @name: A stack's log
# @description: A stack's log
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: stack lines follow
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 80
#
# h9g <host> stack logs [STACK]
#
# Its log (--lines N, --follow)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='logs'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_stack
  if [ "$FOLLOW" = 1 ]; then
    info "Following; Ctrl-C to stop."
    on_interrupt_return ssh_run "$(compose logs --tail 20 -f)" || true
  else
    ssh_run "$(compose logs --tail "$LINES")"
  fi
}
run
