#!/usr/bin/env bash
# @name: List networks
# @description: List networks (read-only)
# @args: [NETWORK] [CONTAINER]
# @flags: [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--ip IP] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 10
#
# h9g <host> networks list [NETWORK] [CONTAINER]
#
# Networks: driver, subnet, gateway, containers (default, read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='list'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_network_list_script | ssh_script | dk_table NAME ID DRIVER SCOPE SUBNET GATEWAY CONTAINERS
}
run
