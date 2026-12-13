#!/usr/bin/env bash
# @name: Force stop
# @description: Kill / hard power-off; last resort
# @flags: [--kind docker] [--guest NAME] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 90
#
# Kill a container, or hard power-off a VM: a last resort.

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='force-stop'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_power force-stop
