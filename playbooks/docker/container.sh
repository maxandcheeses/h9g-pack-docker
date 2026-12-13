#!/usr/bin/env bash
# @name: Container settings
# @description: A container's addresses, ports and mounts; edit any of its settings, roll an edit back, move it between networks
# @kind: actions
# @guests: docker
# @args: [info|edit|rollback|raw|rename|update|connect|disconnect] [NAME]
# @flags: [--action ID] [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--values] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: info=guest; edit=guest name:new image command entrypoint restart cpus memory publish env mount net label hostname run-as device cap-add cap-drop privileged log-driver log-opt health-cmd drop; rollback=guest; raw=guest; rename=guest name; update=guest restart cpus memory; connect=guest network ip; disconnect=guest network
# @values: edit
# @terminal: raw
# @tags: docker, container, ip, ports, env, mounts, edit, rename, restart, limits, network, rollback
#
# h9g <host> container [info|edit|rollback|raw|rename|update|connect|disconnect] [NAME]
#
#   info        image, state, every network with its IP, ports, mounts (default, read-only)
#   edit        any of its settings, starting from what it has now; only what
#               differs changes. Name, restart policy, limits and networks
#               change in place; anything else re-creates it with every other
#               setting carried over, the old one kept stopped as
#               NAME-homelab-old. A compose container is changed in its
#               compose file and re-created by compose; an Unraid template
#               container in its template too, so the web UI agrees
#   rollback    swap it with the NAME-homelab-old the last edit kept
#   raw         a compose container's compose file in $EDITOR (stack edit of
#               its project); needs a terminal
#   rename      give it a new name (--name)
#   update      restart policy (--restart), CPU limit (--cpus 1.5), memory
#               limit (--memory 512m); applies without re-creating it
#   connect     attach it to another network (--network, --ip for a fixed address)
#   disconnect  detach it from a network
#
# edit's fields: --name --image --command --entrypoint --restart --cpus
# --memory --hostname --run-as --privileged yes|no --log-driver --health-cmd
# (none: no health check), and the lists --publish [IP:]HOST:PORT[/udp],
# --env KEY=VALUE, --mount SOURCE:/path[:ro], --net NETWORK[:IP], --label,
# --device, --cap-add, --cap-drop, --log-opt: give a list flag once per item;
# the items given replace the list, and --env '' empties it. Removing a mount
# needs --drop. --values prints what it has now (field and value rows). At a
# terminal without field flags, edit asks for each field.
#
# Changes show the plan (and the diff of any file) and ask y/n; --yes skips
# that and unattended runs need it. The live view's e on a Docker guest runs edit; its
# p passes --guest.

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
  "info|Addresses, ports, mounts (read-only)"
  "edit|Change any of its settings"
  "rollback|Go back to the container the last edit kept"
  "raw|Its compose file in an editor"
  "rename|Rename it"
  "update|Restart policy, CPU or memory limit"
  "connect|Connect it to a network"
  "disconnect|Disconnect it from a network"
)

ACTION='' NAME='' NEW='' RESTART='' CPUS='' MEMORY='' NETWORK='' IP='' VALUES=0 DROP=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --guest) need_value "$@"; shift; NAME=$1 ;;
    --name) need_arg "$@"; dk_edit_flag "$1" "$2"; shift; NEW=$1 ;;
    --restart) need_arg "$@"; dk_edit_flag "$1" "$2"; shift; RESTART=$1 ;;
    --cpus) need_arg "$@"; dk_edit_flag "$1" "$2"; shift; CPUS=$1 ;;
    --memory) need_arg "$@"; dk_edit_flag "$1" "$2"; shift; MEMORY=$1 ;;
    --image|--command|--entrypoint|--publish|--env|--mount|--net|--label|--hostname|--run-as|--device|\
--cap-add|--cap-drop|--privileged|--log-driver|--log-opt|--health-cmd)
      need_arg "$@"; dk_edit_flag "$1" "$2"; shift ;;
    --drop) DROP=1 ;;
    --network) need_value "$@"; shift; NETWORK=$1 ;;
    --ip) need_value "$@"; shift; IP=$1 ;;
    --values) VALUES=1 ;;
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
set -- ${words[@]+"${words[@]}"}
# The first word is an action if it names one, else the name.
if [ $# -gt 0 ] && [ -z "$ACTION" ]; then
  case " $(action_ids)" in *" $1 "*) ACTION=$1; shift ;; esac
fi
# A name typed without an action means info (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$NAME" ]; then NAME=$1; shift; ACTION=${ACTION:-info}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
action_check "$ACTION"
for v in "$NAME" "$NEW" "$NETWORK"; do [ -z "$v" ] || dk_valid_name "$v" || usage_error "not a valid name: $v"; done
case "$RESTART" in ''|no|always|unless-stopped|on-failure) ;; *) usage_error "--restart must be no, always, unless-stopped or on-failure: $RESTART" ;; esac
[ -z "$CPUS" ] || dk_valid_number "$CPUS" || usage_error "--cpus must be a number like 1.5: $CPUS"
[ -z "$MEMORY" ] || dk_valid_size "$MEMORY" || usage_error "--memory must be a size like 512m or 2g: $MEMORY"
[ -z "$IP" ] || dk_valid_ip "$IP" || usage_error "--ip must be an IP address: $IP"

dk_target
[ -n "$NAME" ] || dk_pick NAME container "docker ps -a --format '{{.Names}}'"
ssh_run "docker inspect -f . '$NAME'" >/dev/null 2>&1 || die "no container '$NAME' on ${SSH_DEST}"

# unraid_note -> warns when the Unraid web UI manages this container.
unraid_note() {
  if ssh_run "[ -f '/boot/config/plugins/dockerMan/templates-user/my-$NAME.xml' ]" 2>/dev/null; then
    warn "Unraid manages '$NAME' from a template: the web UI puts its own settings back the next time you edit or update it there"
  fi
}

action_info() { dk_describe "$NAME"; }

action_edit() {
  if [ "$VALUES" = 1 ]; then dk_edit_values "$NAME"; return 0; fi
  if [ "$DROP" = 1 ]; then dk_edit "$NAME" --drop; else dk_edit "$NAME"; fi
}

action_rollback() { dk_rollback "$NAME"; }
action_raw() { dk_raw "$NAME"; }

action_rename() {
  [ -n "$NEW" ] || ask NEW "New name for '$NAME'" ""
  dk_valid_name "$NEW" || usage_error "not a container name: '$NEW'"
  unraid_note
  dk_change "Rename '$NAME' to '$NEW' on ${SSH_DEST}" "docker rename '$NAME' '$NEW'" && ok "renamed to '$NEW'" && NAME=$NEW
}

action_update() {
  local p cmd=docker\ update
  if [ -z "$RESTART$CPUS$MEMORY" ]; then
    is_interactive || usage_error "update needs --restart, --cpus or --memory"
    choose p "Restart policy?" "keep it" no always unless-stopped on-failure
    [ "$p" = 1 ] || RESTART=$(echo no always unless-stopped on-failure | cut -d' ' -f$((p - 1)))
    ask CPUS "CPU limit, e.g. 1.5 (empty: keep)" ""
    ask MEMORY "Memory limit, e.g. 512m (empty: keep)" ""
    [ -z "$CPUS" ] || dk_valid_number "$CPUS" || usage_error "not a number: $CPUS"
    [ -z "$MEMORY" ] || dk_valid_size "$MEMORY" || usage_error "not a size: $MEMORY"
    [ -n "$RESTART$CPUS$MEMORY" ] || { info "Nothing changed."; return 0; }
  fi
  [ -z "$RESTART" ] || cmd+=" --restart $RESTART"
  [ -z "$CPUS" ] || cmd+=" --cpus $CPUS"
  # docker needs a swap limit at least as big as a new memory limit.
  [ -z "$MEMORY" ] || cmd+=" --memory $MEMORY --memory-swap $MEMORY"
  unraid_note
  dk_change "Update '$NAME' on ${SSH_DEST}" "$cmd '$NAME' >/dev/null" && ok "'$NAME' updated"
}

action_connect() {
  [ -n "$NETWORK" ] || dk_pick NETWORK network "docker network ls --format '{{.Name}}'"
  dk_change "Connect '$NAME' to '$NETWORK' on ${SSH_DEST}" "docker network connect${IP:+ --ip $IP} '$NETWORK' '$NAME'" \
    && ok "'$NAME' is on '$NETWORK'"
}

action_disconnect() {
  [ -n "$NETWORK" ] || dk_pick NETWORK network "docker inspect -f '{{range \$n, \$v := .NetworkSettings.Networks}}{{\$n}}{{\"\\n\"}}{{end}}' '$NAME'"
  dk_change "Disconnect '$NAME' from '$NETWORK' on ${SSH_DEST}" "docker network disconnect '$NETWORK' '$NAME'" \
    && ok "'$NAME' left '$NETWORK'"
}

action_menu "$ACTION" info
