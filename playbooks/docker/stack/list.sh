#!/usr/bin/env bash
# @name: List stacks
# @description: List stacks (read-only)
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks:
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 10
#
# h9g <host> stack list [STACK]
#
# Stacks: compose projects Docker knows, plus compose files in
# <PREFIX>_STACKS_DIR (or --dir) that aren't up yet (default, read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='list'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  rows | dk_table STACK STATUS SERVICES RUNNING FILE
}
run
