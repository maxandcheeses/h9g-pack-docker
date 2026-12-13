#!/usr/bin/env bash
# @name: Connect it to a network
# @description: Connect it to a network
# @args: [NAME]
# @flags: [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: guest network ip
# @guests: docker
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 70
#
# h9g <host> container connect [NAME]
#
# Attach it to another network (--network, --ip for a fixed address)
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='connect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  [ -n "$NETWORK" ] || dk_pick NETWORK network "docker network ls --format '{{.Name}}'"
  dk_change "Connect '$NAME' to '$NETWORK' on ${SSH_DEST}" "docker network connect${IP:+ --ip $IP} '$NETWORK' '$NAME'" \
    && ok "'$NAME' is on '$NETWORK'"
}
run
