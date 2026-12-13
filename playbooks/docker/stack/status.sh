#!/usr/bin/env bash
# @name: A stack's containers
# @description: A stack's containers (read-only)
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: stack
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 20
#
# h9g <host> stack status [STACK]
#
# A stack's containers (read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='status'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_stack; ssh_run "$(compose ps -a)"
}
run
