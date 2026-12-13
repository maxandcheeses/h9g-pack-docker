# shellcheck shell=bash
# shellcheck disable=SC2034  # its variables are read by the actions
# What the networks actions share: lib/, the flags (each action takes those its
# @flags lists: flag_ok), the checks, and the target. Sourced by every action
# after it sets ACTION.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../../lib/edit.sh
source "$LIB/edit.sh"

ACTION=${ACTION:-} NETWORK='' CONTAINER='' DRIVER='' SUBNET='' GATEWAY='' PARENT='' IP='' LIST=0 VALUES=0 DROP=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  flag_ok "$1" || usage_error "unknown argument: $1 (try --help)"
  case "$1" in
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
# A name typed without an action means inspect (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$NETWORK" ]; then NETWORK=$1; shift; ACTION=${ACTION:-inspect}; fi
if [ $# -gt 0 ] && [ -z "$CONTAINER" ]; then CONTAINER=$1; shift; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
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

