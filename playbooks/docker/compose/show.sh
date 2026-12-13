#!/usr/bin/env bash
# @name: A stack's compose files
# @description: A stack's compose files (read-only)
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--service NAME] [--image REF] [--restart no|always|unless-stopped|on-failure] [--command CMD] [--publish SPEC]... [--env KEY=VALUE]... [--mount SPEC]... [--replace] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: stack
# @guests: ct
# @results: stack, service, compose-file
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 10
#
# h9g <host> compose show [STACK]
#
# A stack's compose file, and its override file when it has one
# (read-only; the default)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='show'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_need_stack
  step "$FILE on ${DK_WHERE:-$SSH_DEST}"
  ssh_run "cat '$FILE'" | sed 's/^/    /'
  if [ -n "$OVERRIDE" ]; then
    step "$OVERRIDE (its override)"
    ssh_run "cat '$OVERRIDE'" | sed 's/^/    /'
  fi
  result stack "$STACK"
  result compose-file "$FILE"
}
run
