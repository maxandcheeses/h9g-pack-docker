#!/usr/bin/env bash
# @name: Disconnect a container from a network
# @description: Disconnect a container from a network
# @args: [NETWORK] [CONTAINER]
# @flags: [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: network container
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 70
#
# h9g <host> networks disconnect [NETWORK] [CONTAINER]
#
# Detach a container from a network
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='disconnect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_network; need_container
  dk_change "Disconnect '$CONTAINER' from '$NETWORK' on ${SSH_DEST}" \
    "docker network disconnect '$NETWORK' '$CONTAINER'" && ok "'$CONTAINER' left '$NETWORK'"
}
run
