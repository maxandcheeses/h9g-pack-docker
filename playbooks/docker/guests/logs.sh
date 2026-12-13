#!/usr/bin/env bash
# @name: Logs
# @description: A container's log (read-only)
# @flags: [--kind docker] [--guest NAME] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 30
#
# A container's log: --lines N, --follow until Ctrl-C. Read-only.

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='logs'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_logs
