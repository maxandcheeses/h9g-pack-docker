#!/usr/bin/env bash
# @name: Raw definition
# @description: Its definition in $EDITOR (checked, diffed and confirmed)
# @flags: [--kind docker] [--guest NAME] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks:
# @terminal: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 130
#
# Its definition in $EDITOR (a container's compose file, a VM's XML), checked,
# diffed and confirmed. Needs a terminal.

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='raw'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_raw
