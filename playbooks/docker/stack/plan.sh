#!/usr/bin/env bash
# @name: What 'up' would change
# @description: What 'up' would change (read-only)
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: stack
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 30
#
# h9g <host> stack plan [STACK]
#
# Checks the compose file and shows what `up` would change (read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='plan'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  action_plan
}
run
