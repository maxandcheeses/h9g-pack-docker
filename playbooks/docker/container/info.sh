#!/usr/bin/env bash
# @name: Addresses, ports, mounts
# @description: Addresses, ports, mounts (read-only)
# @args: [NAME]
# @flags: [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: guest
# @guests: docker
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 10
#
# h9g <host> container info [NAME]
#
# Image, state, every network with its IP, ports, mounts (default, read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='info'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_describe "$NAME"
}
run
