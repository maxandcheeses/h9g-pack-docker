#!/usr/bin/env bash
# @name: Create a volume
# @description: Create a volume
# @args: [VOLUME]
# @flags: [--volume NAME] [--driver NAME] [--name NEW] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--copy-image IMAGE] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: volume:new driver
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 30
#
# h9g <host> volumes create [VOLUME]
#
# A new volume (--driver, default local)
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='create'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  [ -n "$VOLUME" ] || ask VOLUME "New volume name" ""
  dk_valid_name "$VOLUME" || usage_error "not a volume name: '$VOLUME' (try --help)"
  dk_change "Create volume '$VOLUME' on ${SSH_DEST}" "docker volume create${DRIVER:+ --driver $DRIVER} '$VOLUME'" \
    && ok "volume '$VOLUME' created"
}
run
