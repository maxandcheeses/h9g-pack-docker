#!/usr/bin/env bash
# @name: List volumes
# @description: List volumes (read-only)
# @args: [VOLUME]
# @flags: [--volume NAME] [--driver NAME] [--name NEW] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--copy-image IMAGE] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 10
#
# h9g <host> volumes list [VOLUME]
#
# Volumes: driver, mountpoint, containers using them (default, read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='list'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_volume_list_script | ssh_script | dk_table NAME DRIVER MOUNTPOINT USED-BY
}
run
