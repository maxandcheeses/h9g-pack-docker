#!/usr/bin/env bash
# @name: Rename it
# @description: Rename it
# @args: [NAME]
# @flags: [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: guest name
# @guests: docker
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 50
#
# h9g <host> container rename [NAME]
#
# Give it a new name (--name)
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='rename'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  [ -n "$NEW" ] || ask NEW "New name for '$NAME'" ""
  dk_valid_name "$NEW" || usage_error "not a container name: '$NEW'"
  unraid_note
  dk_change "Rename '$NAME' to '$NEW' on ${SSH_DEST}" "docker rename '$NAME' '$NEW'" && ok "renamed to '$NEW'" && NAME=$NEW
}
run
