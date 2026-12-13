#!/usr/bin/env bash
# @name: Remove a volume
# @description: Remove a volume
# @args: [VOLUME]
# @flags: [--volume NAME] [--driver NAME] [--name NEW] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--copy-image IMAGE] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: volume
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 50
#
# h9g <host> volumes rm [VOLUME]
#
# Remove a volume no container uses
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
  need_volume
  u=$(users "$VOLUME")
  [ -z "$u" ] || die "volume '$VOLUME' is used by: $u (remove those containers first)"
  dk_change "Remove volume '$VOLUME' and all its data on ${SSH_DEST}" "docker volume rm '$VOLUME'" \
    && ok "volume '$VOLUME' removed"
}
run
