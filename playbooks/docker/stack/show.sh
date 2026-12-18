#!/usr/bin/env bash
# @name: A stack's compose file
# @description: A stack's compose file, and its override file when it has one (read-only)
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: stack
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 15
#
# h9g <host> stack show [STACK]
#
# Prints its compose file (and docker-compose.override.yaml when there is
# one) as it is on the host. edit changes it.

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='show'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_stack
  step "$FILE"
  ssh_run "cat '$FILE'"
  if [ -n "$OVERRIDE" ]; then
    step "$OVERRIDE"
    ssh_run "cat '$OVERRIDE'"
  fi
}
run
