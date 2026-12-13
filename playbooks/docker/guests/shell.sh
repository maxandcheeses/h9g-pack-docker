#!/usr/bin/env bash
# @name: Shell
# @description: A shell in a container (docker exec)
# @flags: [--kind docker] [--guest NAME] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks:
# @terminal: true
# @interrupt: passthrough
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 40
#
# A shell in a container (docker exec: bash, else sh). Needs a terminal.

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='shell'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_shell
