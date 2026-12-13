#!/usr/bin/env bash
# @name: Remove an image
# @description: Remove an image
# @args: [IMAGE]
# @flags: [--image REF] [--tag REF]... [--drop] [--all] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: image
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 50
#
# h9g <host> images rm [IMAGE]
#
# Remove an image no container uses
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='rm'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local u
  need_image
  u=$(dk_image_list_script | ssh_script | awk -F'\t' -v i="$IMAGE" '$2 == i || $3 == i { print $6 }')
  [ -z "$u" ] || die "$IMAGE is used by: $u (remove those containers first)"
  dk_change "Remove image $IMAGE on ${SSH_DEST}" "docker image rm '$IMAGE'" && ok "removed $IMAGE"
}
run
