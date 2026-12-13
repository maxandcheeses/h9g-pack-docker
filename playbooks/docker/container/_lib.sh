# shellcheck shell=bash
# shellcheck disable=SC2034  # its variables are read by the actions
# What the container actions share: lib/, the flags (each action takes those its
# @flags lists: flag_ok), the checks, and the target. Sourced by every action
# after it sets ACTION.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../../lib/edit.sh
source "$LIB/edit.sh"

ACTION=${ACTION:-} NAME='' NEW='' RESTART='' CPUS='' MEMORY='' NETWORK='' IP='' VALUES=0 DROP=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  flag_ok "$1" || usage_error "unknown argument: $1 (try --help)"
  case "$1" in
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
# A name typed without an action means info (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$NAME" ]; then NAME=$1; shift; ACTION=${ACTION:-info}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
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

