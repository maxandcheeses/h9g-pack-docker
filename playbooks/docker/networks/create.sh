#!/usr/bin/env bash
# @name: Create a network
# @description: Create a network
# @args: [NETWORK] [CONTAINER]
# @flags: [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: network:new driver subnet gateway parent
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 30
#
# h9g <host> networks create [NETWORK] [CONTAINER]
#
# A new network: --driver (bridge), --subnet, --gateway, and
# --parent for macvlan/ipvlan; empty subnet lets Docker pick
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='create'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local d
  [ -n "$NETWORK" ] || ask NETWORK "New network name" ""
  dk_valid_name "$NETWORK" || usage_error "not a network name: '$NETWORK' (try --help)"
  if [ -z "$DRIVER" ]; then
    choose d "Driver?" "bridge (containers on this host)" "macvlan (own MAC/IP on the LAN)" "ipvlan (own IP on the LAN)"
    DRIVER=$(echo bridge macvlan ipvlan | cut -d' ' -f"$d")
  fi
  [ -n "$SUBNET" ] || ask SUBNET "Subnet, e.g. 192.0.2.0/24 (empty: Docker picks)" ""
  [ -z "$SUBNET" ] || dk_valid_cidr "$SUBNET" || usage_error "not a CIDR: $SUBNET"
  if [ -n "$SUBNET" ] && [ -z "$GATEWAY" ]; then ask GATEWAY "Gateway (empty: Docker picks)" ""; fi
  [ -z "$GATEWAY" ] || dk_valid_ip "$GATEWAY" || usage_error "not an IP address: $GATEWAY"
  if [ "$DRIVER" != bridge ] && [ -z "$PARENT" ]; then
    ask PARENT "Parent interface on the host, e.g. eth0 or br0" ""
    [ -n "$PARENT" ] || usage_error "$DRIVER needs --parent IFACE"
  fi
  [ -z "$PARENT" ] || dk_valid_name "$PARENT" || usage_error "not an interface name: $PARENT"
  local cmd="docker network create --driver $DRIVER"
  [ -z "$SUBNET" ] || cmd+=" --subnet $SUBNET"
  [ -z "$GATEWAY" ] || cmd+=" --gateway $GATEWAY"
  [ -z "$PARENT" ] || cmd+=" -o parent=$PARENT"
  cmd+=" '$NETWORK'"
  dk_change "Create network '$NETWORK' on ${SSH_DEST}" "$cmd" && ok "network '$NETWORK' created"
}
run
