#!/usr/bin/env bash
# @name: Connect a container to a network
# @description: Connect a container to a network
# @args: [NETWORK] [CONTAINER]
# @flags: [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: network container ip
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 60
#
# h9g <host> networks connect [NETWORK] [CONTAINER]
#
# Attach a container to a network (--ip for a fixed address)
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='connect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_network; need_container
  dk_change "Connect '$CONTAINER' to '$NETWORK' on ${SSH_DEST}" \
    "docker network connect${IP:+ --ip $IP} '$NETWORK' '$CONTAINER'" && ok "'$CONTAINER' is on '$NETWORK'"
}
run
