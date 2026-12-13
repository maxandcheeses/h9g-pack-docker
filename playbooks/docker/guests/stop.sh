#!/usr/bin/env bash
# @name: Stop
# @description: Graceful stop, waiting up to --timeout seconds
# @flags: [--kind docker] [--guest NAME] [--timeout S] [--force] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 60
#
# Graceful stop, waiting up to --timeout seconds. If it times out it asks
# whether to force-stop; unattended runs only do that with --force.

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='stop'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_power stop
