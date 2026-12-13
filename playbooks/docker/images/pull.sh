#!/usr/bin/env bash
# @name: Pull an image
# @description: Pull an image
# @args: [IMAGE]
# @flags: [--image REF] [--tag REF]... [--drop] [--all] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: image:new
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 30
#
# h9g <host> images pull [IMAGE]
#
# Pull an image (e.g. nginx:1.27); running containers keep theirs
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='pull'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  [ -n "$IMAGE" ] || ask IMAGE "Image to pull (e.g. nginx:1.27)" ""
  dk_valid_image "$IMAGE" || usage_error "not an image reference: '$IMAGE' (try --help)"
  dk_change "Pull $IMAGE on ${SSH_DEST} (running containers keep their image until re-created)" \
    "docker pull '$IMAGE'" && ok "pulled $IMAGE"
}
run
