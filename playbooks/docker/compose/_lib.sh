# shellcheck shell=bash
# shellcheck disable=SC2034  # its variables are read by the actions
# What the compose actions share: lib/, the flags (each action takes those its
# @flags lists: flag_ok), the checks, and the target. Sourced by every action
# after it sets ACTION.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"

ACTION=${ACTION:-} STACK='' DIR='' SERVICE='' IMAGE='' RESTART=unless-stopped COMMAND='' REPLACE=0 LIST=0
PUBLISH=() ENVS=() MOUNTS=() words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  flag_ok "$1" || usage_error "unknown argument: $1 (try --help)"
  case "$1" in
    --stack) need_value "$@"; shift; STACK=$1 ;;
    --dir) need_value "$@"; shift; DIR=$1 ;;
    --vmid) need_value "$@"; shift; DK_VMID=$1 ;;
    --service) need_value "$@"; shift; SERVICE=$1 ;;
    --image) need_value "$@"; shift; IMAGE=$1 ;;
    --restart) need_value "$@"; shift; RESTART=$1 ;;
    --command) need_arg "$@"; shift; COMMAND=$1 ;;
    --publish) need_arg "$@"; shift; [ -z "$1" ] || PUBLISH+=("$1") ;;
    --env) need_arg "$@"; shift; [ -z "$1" ] || ENVS+=("$1") ;;
    --mount) need_arg "$@"; shift; [ -z "$1" ] || MOUNTS+=("$1") ;;
    --replace) REPLACE=1 ;;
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
if [ $# -gt 0 ] && [ -z "$STACK" ]; then STACK=$1; shift; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
[ -z "$STACK" ] || dk_valid_name "$STACK" || usage_error "--stack: not a stack name: $STACK"
case "$RESTART" in no|always|unless-stopped|on-failure) ;; *) usage_error "--restart must be no, always, unless-stopped or on-failure: $RESTART" ;; esac
dk_stacks_dir

dk_target
dk_compose_require
if [ "$LIST" = 1 ]; then dk_stack_list_script "$DIR" | ssh_script; exit 0; fi
FILE='' WORK='' OVERRIDE=''

