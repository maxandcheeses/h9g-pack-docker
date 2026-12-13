#!/usr/bin/env bash
# @name: Move a stack's tunnel override aside
# @description: Move a stack's tunnel override aside
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--token TOKEN] [--service NAME] [--image REF] [--after SERVICE]... [--replace] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack
# @guests: ct
# @results: stack, tunnel-service, override-file
# @secrets: token
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 30
#
# h9g <host> tunnel remove [STACK]
#
# Moves the tunnel override aside (<file>.homelab-bak); TUNNEL_TOKEN
# stays in .env. Neither changes what runs until `stack up`.
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='remove'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_need_stack
  [ -n "$OVERRIDE" ] || { info "'$STACK' has no override file: nothing to remove."; return 0; }
  ours "$OVERRIDE" || die "$OVERRIDE wasn't written by tunnel add: change it with an editor instead"
  dk_change "Move the tunnel override of '$STACK' aside (TUNNEL_TOKEN stays in .env; nothing running changes until 'stack up')" \
    "mv '$OVERRIDE' '$OVERRIDE.homelab-bak'" \
    && ok "moved to $OVERRIDE.homelab-bak; deploy with: h9g <host> stack up $STACK${DK_VMID:+ --vmid $DK_VMID}"
  result stack "$STACK"
}
run
