#!/usr/bin/env bash
# @name: Docker inspect
# @description: Everything docker knows about it (docker inspect, JSON) (read-only)
# @args: [NAME]
# @flags: [--guest NAME] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: guest
# @guests: docker
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 15
#
# h9g <host> container inspect [NAME]
#
# Everything docker knows about it (docker inspect, JSON) (read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='inspect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  ssh_run "docker inspect '$NAME'"
}
run
