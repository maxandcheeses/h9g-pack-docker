#!/usr/bin/env bash
# @name: Pull a stack's images
# @description: Pull a stack's images
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 40
#
# h9g <host> stack pull [STACK]
#
# Pulls its images; nothing running changes
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='pull'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_stack
  step "Pulling images for '$STACK' (nothing running changes)"
  ssh_run "$(compose pull)"
}
run
