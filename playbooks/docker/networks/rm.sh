#!/usr/bin/env bash
# @name: Remove a network
# @description: Remove a network
# @args: [NETWORK] [CONTAINER]
# @flags: [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: network
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 50
#
# h9g <host> networks rm [NETWORK] [CONTAINER]
#
# Remove a network nothing uses (never bridge, host or none)
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='rm'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local users
  need_network
  case "$NETWORK" in bridge|host|none) die "'$NETWORK' is one of Docker's own networks: it can't be removed" ;; esac
  users=$(ssh_run "docker network inspect -f '{{range .Containers}}{{.Name}} {{end}}' '$NETWORK'") \
    || die "no network '$NETWORK' on ${SSH_DEST}"
  [ -z "${users// /}" ] || die "network '$NETWORK' is in use by: $users (disconnect them first)"
  dk_change "Remove network '$NETWORK' on ${SSH_DEST}" "docker network rm '$NETWORK'" && ok "network '$NETWORK' removed"
}
run
