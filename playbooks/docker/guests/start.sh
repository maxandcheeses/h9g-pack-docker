#!/usr/bin/env bash
# @name: Start
# @description: Start a stopped guest
# @flags: [--kind docker] [--guest NAME] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 50
#
# Start a stopped guest.

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='start'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_power start
