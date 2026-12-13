#!/usr/bin/env bash
# @name: Disconnect it from a network
# @description: Disconnect it from a network
# @args: [NAME]
# @flags: [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: guest network
# @guests: docker
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 80
#
# h9g <host> container disconnect [NAME]
#
# Detach it from a network
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='disconnect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  [ -n "$NETWORK" ] || dk_pick NETWORK network "docker inspect -f '{{range \$n, \$v := .NetworkSettings.Networks}}{{\$n}}{{\"\\n\"}}{{end}}' '$NAME'"
  dk_change "Disconnect '$NAME' from '$NETWORK' on ${SSH_DEST}" "docker network disconnect '$NETWORK' '$NAME'" \
    && ok "'$NAME' left '$NETWORK'"
}
run
