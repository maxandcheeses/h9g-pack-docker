#!/usr/bin/env bash
# @name: Stop and remove a stack's containers
# @description: Stop and remove a stack's containers
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 60
#
# h9g <host> stack down [STACK]
#
# Stops and removes its containers (volumes are kept)
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='down'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_stack; dk_change "Stop and remove '$STACK' (volumes are kept)" "$(compose down)" && ok "'$STACK' is down"
}
run
