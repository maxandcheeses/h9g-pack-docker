# shellcheck shell=bash
# shellcheck disable=SC2034  # its variables are read by the actions
# What the volumes actions share: lib/, the flags (each action takes those its
# @flags lists: flag_ok), the checks, and the target. Sourced by every action
# after it sets ACTION.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../../lib/edit.sh
source "$LIB/edit.sh"

ACTION=${ACTION:-} VOLUME='' DRIVER='' LIST=0 VALUES=0 COPY_IMAGE=alpine:3.20
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  flag_ok "$1" || usage_error "unknown argument: $1 (try --help)"
  case "$1" in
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
# A name typed without an action means inspect (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$VOLUME" ]; then VOLUME=$1; shift; ACTION=${ACTION:-inspect}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
[ -z "$VOLUME" ] || dk_valid_name "$VOLUME" || usage_error "not a volume name: $VOLUME"
[ -z "$DRIVER" ] || dk_valid_name "$DRIVER" || usage_error "not a driver name: $DRIVER"

dk_target
if [ "$LIST" = 1 ]; then dk_volume_list_script | ssh_script; exit 0; fi

need_volume() { [ -n "$VOLUME" ] || dk_pick VOLUME volume "docker volume ls -q"; }
# users NAME -> containers that mount the volume (empty: none).
users() { dk_volume_list_script | ssh_script | awk -F'\t' -v v="$1" '$2 == v { print $5 }'; }

