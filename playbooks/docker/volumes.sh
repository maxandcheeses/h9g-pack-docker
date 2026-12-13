#!/usr/bin/env bash
# @name: Docker volumes
# @description: List, inspect, create, edit and remove Docker volumes; clean up unused ones
# @kind: actions
# @args: [list|inspect|create|edit|rm|prune] [VOLUME]
# @flags: [--action ID] [--volume NAME] [--driver NAME] [--name NEW] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--copy-image IMAGE] [--values] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: inspect=volume; create=volume:new driver; edit=volume name:new driver label opt; rm=volume
# @values: edit
# @tags: docker, volume, storage, mount
#
# h9g <host> volumes [list|inspect|create|edit|rm|prune] [VOLUME]
#
#   list      volumes: driver, mountpoint, containers using them (default, read-only)
#   inspect   one volume: driver, mountpoint, size, labels, users (read-only)
#   create    a new volume (--driver, default local)
#   edit      its name, driver, labels or options (--name --driver, lists
#             --label and --opt). Docker can't change a volume, so a new one
#             is made and the data copied with a throwaway container
#             (--copy-image, default alpine:3.20); containers using it are
#             stopped, removed and created again unchanged but for the
#             volume. A new name keeps the old volume; the same name keeps a
#             copy as NAME-homelab-old. If a step fails, the containers are
#             put back as they were. --values prints what it has now
#   rm        remove a volume no container uses
#   prune     remove every volume no container uses: lists them first, then
#             removes exactly those
#
# Changes show the exact docker command and ask y/n; --yes skips that and
# unattended runs need it. --list prints
# tab-separated rows for the live view: volume name driver mountpoint used-by.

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
  "list|List volumes (read-only)"
  "inspect|Inspect a volume (read-only)"
  "create|Create a volume"
  "edit|Change a volume's name, driver, labels or options (copies its data)"
  "rm|Remove a volume"
  "prune|Remove unused volumes (lists them first)"
)

ACTION='' VOLUME='' DRIVER='' LIST=0 VALUES=0 COPY_IMAGE=alpine:3.20
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --volume) need_value "$@"; shift; VOLUME=$1 ;;
    --driver) need_arg "$@"; edit_flag driver "$2"; shift; DRIVER=$1 ;;
    --name|--label|--opt) need_arg "$@"; edit_flag "${1#--}" "$2"; shift ;;
    --copy-image) need_value "$@"; shift; COPY_IMAGE=$1 ;;
    --values) VALUES=1 ;;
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
set -- ${words[@]+"${words[@]}"}
# The first word is an action if it names one, else the volume.
if [ $# -gt 0 ] && [ -z "$ACTION" ]; then
  case " $(action_ids)" in *" $1 "*) ACTION=$1; shift ;; esac
fi
# A name typed without an action means inspect (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$VOLUME" ]; then VOLUME=$1; shift; ACTION=${ACTION:-inspect}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
action_check "$ACTION"
[ -z "$VOLUME" ] || dk_valid_name "$VOLUME" || usage_error "not a volume name: $VOLUME"
[ -z "$DRIVER" ] || dk_valid_name "$DRIVER" || usage_error "not a driver name: $DRIVER"

dk_target
if [ "$LIST" = 1 ]; then dk_volume_list_script | ssh_script; exit 0; fi

need_volume() { [ -n "$VOLUME" ] || dk_pick VOLUME volume "docker volume ls -q"; }
# users NAME -> containers that mount the volume (empty: none).
users() { dk_volume_list_script | ssh_script | awk -F'\t' -v v="$1" '$2 == v { print $5 }'; }

action_list() { dk_volume_list_script | ssh_script | dk_table NAME DRIVER MOUNTPOINT USED-BY; }

action_inspect() {
  need_volume
  ssh_run "docker volume inspect -f 'Name:       {{.Name}}
Driver:     {{.Driver}}
Mountpoint: {{.Mountpoint}}
Created:    {{.CreatedAt}}
Labels:{{range \$k, \$v := .Labels}}
  {{\$k}}={{\$v}}{{end}}' '$VOLUME' && printf 'Size:       %s\n' \"\$(du -sh \"\$(docker volume inspect -f '{{.Mountpoint}}' '$VOLUME')\" 2>/dev/null | cut -f1 || echo '?')\""
  printf 'Used by:    %s\n' "$(users "$VOLUME" | sed 's/^$/-/')"
}

action_create() {
  [ -n "$VOLUME" ] || ask VOLUME "New volume name" ""
  dk_valid_name "$VOLUME" || usage_error "not a volume name: '$VOLUME' (try --help)"
  dk_change "Create volume '$VOLUME' on ${SSH_DEST}" "docker volume create${DRIVER:+ --driver $DRIVER} '$VOLUME'" \
    && ok "volume '$VOLUME' created"
}

action_edit() {
  need_volume
  edit_dir
  ssh_run "docker volume inspect '$VOLUME'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no volume '$VOLUME' on ${SSH_DEST}"
  ssh_run "ids=\$(docker ps -aq --filter volume='$VOLUME'); if [ -n \"\$ids\" ]; then docker inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/users.json" || die "can't read the containers using '$VOLUME'"
  ssh_run "ids=\$(docker ps -aq --filter volume='$VOLUME' | xargs docker inspect -f '{{.Image}}' 2>/dev/null | sort -u); if [ -n \"\$ids\" ]; then docker image inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/images.json" 2>/dev/null || echo '[]' >"$EDIT_DIR/images.json"
  local a=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users.json" --images "$EDIT_DIR/images.json" --copy-image "$COPY_IMAGE")
  if [ "$VALUES" = 1 ]; then edit_values volume "${a[@]}"; return 0; fi
  edit_has_fields || edit_ask volume "${a[@]}"
  edit_has_fields || { info "Nothing changed."; return 0; }
  edit_apply volume "Edit volume '$VOLUME' on ${SSH_DEST}" "${a[@]}"
}

action_rm() {
  local u
  need_volume
  u=$(users "$VOLUME")
  [ -z "$u" ] || die "volume '$VOLUME' is used by: $u (remove those containers first)"
  dk_change "Remove volume '$VOLUME' and all its data on ${SSH_DEST}" "docker volume rm '$VOLUME'" \
    && ok "volume '$VOLUME' removed"
}

action_prune() {
  local unused cmd=docker\ volume\ rm
  unused=$(dk_volume_list_script | ssh_script | awk -F'\t' '$5 == "" { print $2 }')
  if [ -z "$unused" ]; then ok "every volume is in use: nothing to remove"; return 0; fi
  info "Unused volumes (their data goes with them):"
  printf '%s\n' "$unused" | sed 's/^/      /'
  for v in $unused; do dk_valid_name "$v" && cmd+=" '$v'"; done
  dk_change "Remove $(printf '%s\n' "$unused" | wc -l | tr -d ' ') unused volume(s) on ${SSH_DEST}" "$cmd" && ok "removed"
}

action_menu "$ACTION" list
