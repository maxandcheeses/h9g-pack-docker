#!/usr/bin/env bash
# @name: Its compose file in an editor
# @description: Its compose file in an editor
# @args: [NAME]
# @flags: [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: guest
# @guests: docker
# @terminal: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 40
#
# h9g <host> container raw [NAME]
#
# A compose container's compose file in $EDITOR, checked by docker compose
# on the host, diffed and confirmed before it is saved; stack up deploys it.
# Needs a terminal
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='raw'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_raw "$NAME"
}
run
