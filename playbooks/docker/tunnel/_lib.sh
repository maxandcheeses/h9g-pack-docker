# shellcheck shell=bash
# shellcheck disable=SC2034  # its variables are read by the actions
# What the tunnel actions share: lib/, the flags (each action takes those its
# @flags lists: flag_ok), the checks, and the target. Sourced by every action
# after it sets ACTION.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"

MARK='# Written by h9g (docker/tunnel add)'
ACTION=${ACTION:-} STACK='' DIR='' TOKEN='' TSERVICE=cloudflared IMAGE=cloudflare/cloudflared:latest REPLACE=0 LIST=0
AFTER=() words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  flag_ok "$1" || usage_error "unknown argument: $1 (try --help)"
  case "$1" in
    --stack) need_value "$@"; shift; STACK=$1 ;;
    --dir) need_value "$@"; shift; DIR=$1 ;;
    --vmid) need_value "$@"; shift; DK_VMID=$1 ;;
    --token) need_arg "$@"; shift; TOKEN=$1 ;;
    --service) need_value "$@"; shift; TSERVICE=$1 ;;
    --image) need_value "$@"; shift; IMAGE=$1 ;;
    --after) need_arg "$@"; shift; [ -z "$1" ] || AFTER+=("$1") ;;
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
# The token is checked here, before any host is touched, and never echoed.
# (Length apart: macOS's regex engine refuses {n,m} bounds over 255.)
valid_token() { [ ${#1} -ge 32 ] && [ ${#1} -le 4096 ] && [[ $1 =~ ^[A-Za-z0-9+/=_-]+$ ]]; }
if [ -n "$TOKEN" ] && ! valid_token "$TOKEN"; then
  usage_error "--token takes one word of letters, digits and + / = _ - (a tunnel token, from the Cloudflare dashboard)"
fi
dk_stacks_dir

dk_target
dk_compose_require
if [ "$LIST" = 1 ]; then dk_stack_list_script "$DIR" | ssh_script; exit 0; fi
FILE='' WORK='' OVERRIDE=''

# ours FILE -> 0 when FILE on the host is an override this playbook wrote.
ours() { ssh_run "head -n 1 '$1' 2>/dev/null" | grep -qF "$MARK"; }

has_token() { ssh_run "grep -Eq '^[[:space:]]*(export[[:space:]]+)?TUNNEL_TOKEN[[:space:]]*=[[:space:]]*[^[:space:]]' '$WORK/.env' 2>/dev/null"; }

# put LOCAL REMOTE -> uploads LOCAL as REMOTE, readable only by its owner.
put() {
  dk_valid_path "$2" || die "not a safe path: $2"
  ssh_pipe "umask 077 && cat > '$2'" <"$1"
}

