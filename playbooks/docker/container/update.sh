#!/usr/bin/env bash
# @name: Restart policy, CPU or memory limit
# @description: Restart policy, CPU or memory limit
# @args: [NAME]
# @flags: [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: guest restart cpus memory
# @guests: docker
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 60
#
# h9g <host> container update [NAME]
#
# Restart policy (--restart), CPU limit (--cpus 1.5), memory
# limit (--memory 512m); applies without re-creating it
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='update'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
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
run
