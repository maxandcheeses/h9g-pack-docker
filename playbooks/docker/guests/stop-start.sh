#!/usr/bin/env bash
# @name: Stop, then start
# @description: Graceful stop, then start
# @flags: [--kind docker] [--guest NAME] [--timeout S] [--force] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STOP_TIMEOUT
# @mounts: ssh
# @order: 80
#
# Graceful stop, then start. --timeout and --force as for stop.

set -euo pipefail
# shellcheck disable=SC2034  # read by lib/dockerguests.sh
ACTION='stop-start'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dg_power stop-start
