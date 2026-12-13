#!/usr/bin/env bash
# @name: Docker networks
# @description: List, inspect, create, edit and remove Docker networks; connect containers to them
# @kind: actions
# @args: [list|inspect|create|edit|rm|connect|disconnect] [NETWORK] [CONTAINER]
# @flags: [--action ID] [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--values] [--ip IP] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: inspect=network; create=network:new driver subnet gateway parent; edit=network name:new driver subnet gateway ip-range parent internal attachable label opt drop; rm=network; connect=network container ip; disconnect=network container
# @values: edit
# @tags: docker, network, ip, subnet, macvlan, bridge
#
# h9g <host> networks [list|inspect|create|edit|rm|connect|disconnect] [NETWORK] [CONTAINER]
#
#   list         networks: driver, subnet, gateway, containers (default, read-only)
#   inspect      one network and every container's address on it (read-only)
#   create       a new network: --driver (bridge), --subnet, --gateway, and
#                --parent for macvlan/ipvlan; empty subnet lets Docker pick
#   edit         change any of its settings (--name --driver --subnet --gateway
#                --ip-range --parent --internal --attachable, lists --label
#                and --opt), starting from what it has now. Docker can't
#                change a network, so it is re-created: its containers are
#                disconnected and reconnected with their fixed addresses
#                (a fixed address outside a new subnet needs --drop), and if
#                a step fails the old network comes back. Never Docker's own
#                networks or a compose project's (stack edit). --values
#                prints what it has now
#   rm           remove a network nothing uses (never bridge, host or none)
#   connect      attach a container to a network (--ip for a fixed address)
#   disconnect   detach a container from a network
#
# Changes show the exact docker command and ask y/n; --yes skips that and
# unattended runs need it. --list prints
# tab-separated rows for the live view: network name id driver scope subnets gateways
# containers.

set -euo pipefail
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../.." && pwd)/lib}
# shellcheck source=../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../lib/edit.sh
source "$LIB/edit.sh"

# shellcheck disable=SC2034  # read by action_menu (lib/common.sh)
ACTIONS=(
  "list|List networks (read-only)"
  "inspect|Inspect a network and its containers' addresses (read-only)"
  "create|Create a network"
  "edit|Change a network's settings (re-creates it)"
  "rm|Remove a network"
  "connect|Connect a container to a network"
  "disconnect|Disconnect a container from a network"
)

ACTION='' NETWORK='' CONTAINER='' DRIVER='' SUBNET='' GATEWAY='' PARENT='' IP='' LIST=0 VALUES=0 DROP=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --network) need_value "$@"; shift; NETWORK=$1 ;;
    --container|--guest) need_value "$@"; shift; CONTAINER=$1 ;;
    --driver) need_arg "$@"; edit_flag driver "$2"; shift; DRIVER=$1 ;;
    --subnet) need_arg "$@"; edit_flag subnet "$2"; shift; SUBNET=$1 ;;
    --gateway) need_arg "$@"; edit_flag gateway "$2"; shift; GATEWAY=$1 ;;
    --parent) need_arg "$@"; edit_flag parent "$2"; shift; PARENT=$1 ;;
    --name|--ip-range|--internal|--attachable|--label|--opt) need_arg "$@"; edit_flag "${1#--}" "$2"; shift ;;
    --values) VALUES=1 ;;
    --drop) DROP=1 ;;
    --ip) need_value "$@"; shift; IP=$1 ;;
    --list) LIST=1 ;;
    --host) need_value "$@"; shift; TARGET_HOST=$1 ;;
    --port) need_value "$@"; shift; TARGET_PORT=$1 ;;
    --user) need_value "$@"; shift; TARGET_USER=$1 ;;
    --ssh-alias) need_value "$@"; shift; TARGET_ALIAS=$1 ;;
    --yes|-y) export HOMELAB_ASSUME_YES=1 ;;
    -h|--help) show_help "$0"; exit 0 ;;
    -*) usage_error "unknown argument: $1 (try --help)" ;;
    *) words+=("$1") ;;
  esac
  shift
done
# Positional words: [action] [network] [container].
set -- ${words[@]+"${words[@]}"}
# The first word is an action if it names one, else the network.
if [ $# -gt 0 ] && [ -z "$ACTION" ]; then
  case " $(action_ids)" in *" $1 "*) ACTION=$1; shift ;; esac
fi
# A name typed without an action means inspect (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$NETWORK" ]; then NETWORK=$1; shift; ACTION=${ACTION:-inspect}; fi
if [ $# -gt 0 ] && [ -z "$CONTAINER" ]; then CONTAINER=$1; shift; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
action_check "$ACTION"
[ -z "$NETWORK" ] || dk_valid_name "$NETWORK" || usage_error "not a network name: $NETWORK"
[ -z "$CONTAINER" ] || dk_valid_name "$CONTAINER" || usage_error "not a container name: $CONTAINER"
case "$DRIVER" in ''|bridge|macvlan|ipvlan) ;; *) usage_error "--driver must be bridge, macvlan or ipvlan: $DRIVER" ;; esac
[ -z "$SUBNET" ] || dk_valid_cidr "$SUBNET" || usage_error "--subnet must be a CIDR like 192.0.2.0/24: $SUBNET"
[ -z "$GATEWAY" ] || dk_valid_ip "$GATEWAY" || usage_error "--gateway must be an IP address: $GATEWAY"
[ -z "$IP" ] || dk_valid_ip "$IP" || usage_error "--ip must be an IP address: $IP"
[ -z "$PARENT" ] || dk_valid_name "$PARENT" || usage_error "--parent must be an interface name: $PARENT"

dk_target
if [ "$LIST" = 1 ]; then dk_network_list_script | ssh_script; exit 0; fi

need_network()   { [ -n "$NETWORK" ] || dk_pick NETWORK network "docker network ls --format '{{.Name}}'"; }
need_container() { [ -n "$CONTAINER" ] || dk_pick CONTAINER container "docker ps -a --format '{{.Names}}'"; }

action_list() {
  dk_network_list_script | ssh_script | dk_table NAME ID DRIVER SCOPE SUBNET GATEWAY CONTAINERS
}

action_inspect() {
  need_network
  ssh_run "docker network inspect -f 'Name:     {{.Name}} ({{.Id}})
Driver:   {{.Driver}}, scope {{.Scope}}{{if .Internal}}, internal{{end}}{{if .Attachable}}, attachable{{end}}
Subnets:{{range .IPAM.Config}}
  {{index . \"Subnet\"}}{{with index . \"Gateway\"}} via {{.}}{{end}}{{with index . \"IPRange\"}} (range {{.}}){{end}}{{end}}
Options:{{range \$k, \$v := .Options}}
  {{\$k}}={{\$v}}{{end}}
Containers:{{range .Containers}}
  {{.Name}}  {{.IPv4Address}}{{if .MacAddress}}  mac {{.MacAddress}}{{end}}{{end}}' '$NETWORK'"
}

action_create() {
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

action_edit() {
  need_network
  edit_dir
  ssh_run "docker network inspect '$NETWORK'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no network '$NETWORK' on ${SSH_DEST}"
  ssh_run "ids=\$(docker network inspect -f '{{range \$k, \$v := .Containers}}{{\$k}} {{end}}' '$NETWORK'); if [ -n \"\$ids\" ]; then docker inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/users.json" || die "can't read the containers on '$NETWORK'"
  local a=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users.json")
  if [ "$VALUES" = 1 ]; then edit_values network "${a[@]}"; return 0; fi
  edit_has_fields || edit_ask network "${a[@]}"
  edit_has_fields || { info "Nothing changed."; return 0; }
  [ "$DROP" = 0 ] || a+=(--drop)
  edit_apply network "Edit network '$NETWORK' on ${SSH_DEST}" "${a[@]}"
}

action_rm() {
  local users
  need_network
  case "$NETWORK" in bridge|host|none) die "'$NETWORK' is one of Docker's own networks: it can't be removed" ;; esac
  users=$(ssh_run "docker network inspect -f '{{range .Containers}}{{.Name}} {{end}}' '$NETWORK'") \
    || die "no network '$NETWORK' on ${SSH_DEST}"
  [ -z "${users// /}" ] || die "network '$NETWORK' is in use by: $users (disconnect them first)"
  dk_change "Remove network '$NETWORK' on ${SSH_DEST}" "docker network rm '$NETWORK'" && ok "network '$NETWORK' removed"
}

action_connect() {
  need_network; need_container
  dk_change "Connect '$CONTAINER' to '$NETWORK' on ${SSH_DEST}" \
    "docker network connect${IP:+ --ip $IP} '$NETWORK' '$CONTAINER'" && ok "'$CONTAINER' is on '$NETWORK'"
}

action_disconnect() {
  need_network; need_container
  dk_change "Disconnect '$CONTAINER' from '$NETWORK' on ${SSH_DEST}" \
    "docker network disconnect '$NETWORK' '$CONTAINER'" && ok "'$CONTAINER' left '$NETWORK'"
}

action_menu "$ACTION" list
