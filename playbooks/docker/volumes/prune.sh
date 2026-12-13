#!/usr/bin/env bash
# @name: Remove unused volumes (lists them first)
# @description: Remove unused volumes (lists them first)
# @args: [VOLUME]
# @flags: [--volume NAME] [--driver NAME] [--name NEW] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--copy-image IMAGE] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks:
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 60
#
# h9g <host> volumes prune [VOLUME]
#
# Remove every volume no container uses: lists them first, then
# removes exactly those
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='prune'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local unused cmd=docker\ volume\ rm
  unused=$(dk_volume_list_script | ssh_script | awk -F'\t' '$5 == "" { print $2 }')
  if [ -z "$unused" ]; then ok "every volume is in use: nothing to remove"; return 0; fi
  info "Unused volumes (their data goes with them):"
  printf '%s\n' "$unused" | sed 's/^/      /'
  for v in $unused; do dk_valid_name "$v" && cmd+=" '$v'"; done
  dk_change "Remove $(printf '%s\n' "$unused" | wc -l | tr -d ' ') unused volume(s) on ${SSH_DEST}" "$cmd" && ok "removed"
}
run
