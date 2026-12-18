#!/usr/bin/env bash
# @name: Its compose file
# @description: The compose file it comes from (read-only)
# @args: [NAME]
# @flags: [--guest NAME] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: guest
# @guests: docker
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 35
#
# h9g <host> container compose [NAME]
#
# The compose file it comes from (read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='compose'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_show_compose "$NAME"
}
run
