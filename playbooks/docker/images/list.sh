#!/usr/bin/env bash
# @name: List images
# @description: List images (read-only)
# @args: [IMAGE]
# @flags: [--image REF] [--tag REF]... [--drop] [--all] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 10
#
# h9g <host> images list [IMAGE]
#
# Images: id, size, age, containers using them (default, read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='list'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  dk_image_list_script | ssh_script | dk_table IMAGE ID SIZE CREATED USED-BY
}
run
