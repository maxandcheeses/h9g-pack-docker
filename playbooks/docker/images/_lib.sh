# shellcheck shell=bash
# shellcheck disable=SC2034  # its variables are read by the actions
# What the images actions share: lib/, the flags (each action takes those its
# @flags lists: flag_ok), the checks, and the target. Sourced by every action
# after it sets ACTION.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../../lib/edit.sh
source "$LIB/edit.sh"

ACTION=${ACTION:-} IMAGE='' ALL=0 LIST=0 VALUES=0 DROP=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  flag_ok "$1" || usage_error "unknown argument: $1 (try --help)"
  case "$1" in
    --image) need_value "$@"; shift; IMAGE=$1 ;;
    --all) ALL=1 ;;
    --tag) need_arg "$@"; edit_flag tag "$2"; shift ;;
    --values) VALUES=1 ;;
    --drop) DROP=1 ;;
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
if [ $# -gt 0 ] && [ -z "$IMAGE" ]; then IMAGE=$1; shift; ACTION=${ACTION:-inspect}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
[ -z "$IMAGE" ] || dk_valid_image "$IMAGE" || usage_error "not an image reference: $IMAGE"

dk_target
if [ "$LIST" = 1 ]; then dk_image_list_script | ssh_script; exit 0; fi

need_image() { [ -n "$IMAGE" ] || dk_pick IMAGE image "docker image ls --format '{{.Repository}}:{{.Tag}}' | grep -v '<none>'"; }

