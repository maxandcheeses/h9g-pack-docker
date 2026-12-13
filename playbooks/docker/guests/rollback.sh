#!/usr/bin/env bash
# @name: Roll back
# @description: Go back to the container the last edit kept
# @flags: [--kind docker] [--guest NAME] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 120
#
# Go back to the container the last edit kept (containers only).

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='rollback'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_rollback
