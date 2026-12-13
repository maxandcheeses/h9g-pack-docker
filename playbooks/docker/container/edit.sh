#!/usr/bin/env bash
# @name: Change any of its settings
# @description: Change any of its settings
# @args: [NAME]
# @flags: [--guest NAME] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--network NAME] [--ip IP] [--values] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: guest name:new image command entrypoint restart cpus memory publish env mount net label hostname run-as device cap-add cap-drop privileged log-driver log-opt health-cmd drop
# @guests: docker
# @values: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 20
#
# h9g <host> container edit [NAME]
#
# Any of its settings, starting from what it has now; only what
# differs changes. Name, restart policy, limits and networks
# change in place; anything else re-creates it with every other
# setting carried over, the old one kept stopped as
# NAME-homelab-old. A compose container is changed in its
# compose file and re-created by compose; an Unraid template
# container in its template too, so the web UI agrees
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='edit'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  if [ "$VALUES" = 1 ]; then dk_edit_values "$NAME"; return 0; fi
  if [ "$DROP" = 1 ]; then dk_edit "$NAME" --drop; else dk_edit "$NAME"; fi
}
run
