#!/usr/bin/env bash
# @name: Docker host debugging
# @description: Read-only checks on a Docker host: engine, containers, health, networks, disk use, events
# @kind: debug
# @flags: [--action ID] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--lines N] [--unit NAME] [--mode errors|unit|recent|follow] [--follow] [--dmesg errors|all]
# @asks: logs=mode unit lines; dmesg=dmesg
# @tags: docker, debug, containers, health, networks, disk, events, logs
#
# Every action only reads: nothing is restarted, pulled or removed. It asks
# which Docker host to use (a host from a list, or an ssh config alias) and
# which check to run; flags answer those for unattended use (without a
# terminal: "overview").
#
# Actions:
#   overview    host, uptime, memory, disks, then the Docker engine and counts
#   containers  every container: state, health, ports, IP addresses
#   unhealthy   containers that are unhealthy, restarting or exited with an error
#   networks    networks with their subnets and containers
#   disk        what images, containers, volumes and build cache take up
#   events      the engine's events in the last hour
#   dmesg       kernel messages (errors/warnings or all)
#   logs        system log: errors, one unit (e.g. docker), recent, or follow live
#   top         top processes by CPU and memory
#   network     addresses, routes, listening ports

set -euo pipefail
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../.." && pwd)/lib}
# shellcheck source=../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../lib/debug.sh
source "$LIB/debug.sh"
# shellcheck source=../../lib/docker.sh
source "$LIB/docker.sh"

# shellcheck disable=SC2034  # read by action_menu (lib/common.sh)
ACTIONS=(
  "overview|Overview: host and Docker engine"
  "containers|Containers: state, health, ports, IPs"
  "unhealthy|Unhealthy, restarting or failed containers"
  "networks|Networks and their containers"
  "disk|Docker disk use"
  "events|Engine events (last hour)"
  "dmesg|Kernel messages (dmesg)"
  "logs|System log"
  "top|Top processes"
  "network|Network: addresses, routes, ports"
)

ACTION=''
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target, DBG_* by lib/debug.sh
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --host) need_value "$@"; shift; TARGET_HOST=$1 ;;
    --port) need_value "$@"; shift; TARGET_PORT=$1 ;;
    --user) need_value "$@"; shift; TARGET_USER=$1 ;;
    --ssh-alias) need_value "$@"; shift; TARGET_ALIAS=$1 ;;
    --lines) need_value "$@"; shift; DBG_LINES=$1 ;;
    --unit) need_value "$@"; shift; DBG_UNIT=$1 ;;
    --mode) need_value "$@"; shift; DBG_LOG_MODE=$1 ;;
    --follow|-f) DBG_LOG_MODE=follow ;;
    --dmesg) need_value "$@"; shift; DBG_DMESG=$1 ;;
    -h|--help) show_help "$0"; exit 0 ;;
    *) usage_error "unknown argument: $1 (try --help)" ;;
  esac
  shift
done
require_cmd ssh
action_check "$ACTION"
dbg_check_flags

action_overview() {
  dbg_overview
  step "Docker engine"
  ssh_run "docker info --format 'Version:    {{.ServerVersion}} ({{.OperatingSystem}})
Storage:    {{.Driver}} in {{.DockerRootDir}}
Containers: {{.Containers}} ({{.ContainersRunning}} running, {{.ContainersPaused}} paused, {{.ContainersStopped}} stopped)
Images:     {{.Images}}'"
}

action_containers() {
  step "Containers"
  dk_guest_list_script | ssh_script \
    | awk -F'\t' -v OFS='\t' '{ print "c", $2, $3, $10, $11 }' | dk_table NAME STATE IMAGE ADDRESSES
  step "Health and ports"
  ssh_run "docker ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"
}

action_unhealthy() {
  step "Containers that need a look"
  ssh_script <<'REMOTE'
bad=$( { docker ps -a --filter health=unhealthy --format '{{.Names}}\t{{.Status}}'
         docker ps -a --filter status=restarting --format '{{.Names}}\t{{.Status}}'
         docker ps -a --filter status=exited --format '{{.Names}}\t{{.Status}}' | grep -v 'Exited (0)'
       } | sort -u )
if [ -n "$bad" ]; then echo "$bad"; else echo "none: everything is running, healthy or exited cleanly"; fi
REMOTE
}

action_networks() { step "Networks"; dk_network_list_script | ssh_script | dk_table NAME ID DRIVER SCOPE SUBNET GATEWAY CONTAINERS; }
action_disk()     { step "Docker disk use"; ssh_run "docker system df"; }
action_events()   { step "Engine events, last hour"; ssh_run "docker events --since 1h --until 0s --format '{{.Time}} {{.Type}} {{.Action}} {{.Actor.Attributes.name}}' | tail -n ${DBG_LINES:-100}"; }
action_dmesg()    { dbg_dmesg; }
action_logs()     { dbg_logs; }
action_top()      { dbg_top; }
action_network()  { dbg_network; }

dk_target
info "using ${SSH_DEST}${SSH_PORT:+ port $SSH_PORT}"
action_menu "$ACTION" overview
