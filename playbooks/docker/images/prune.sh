#!/usr/bin/env bash
# @name: Remove dangling (or with --all, unused) images
# @description: Remove dangling (or with --all, unused) images
# @args: [IMAGE]
# @flags: [--image REF] [--tag REF]... [--drop] [--all] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: all
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 60
#
# h9g <host> images prune [IMAGE]
#
# Remove dangling images (untagged leftovers); with --all, every
# image no container uses. Lists them first, removes exactly those
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='prune'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local rows refs cmd=docker\ image\ rm what=dangling
  rows=$(dk_image_list_script | ssh_script)
  if [ "$ALL" = 1 ]; then
    what=unused
    refs=$(printf '%s\n' "$rows" | awk -F'\t' '$6 == "" { print ($2 ~ /<none>/ ? $3 : $2) }')
  else
    refs=$(printf '%s\n' "$rows" | awk -F'\t' '$6 == "" && $2 ~ /<none>/ { print $3 }')
  fi
  if [ -z "$refs" ]; then ok "no $what images: nothing to remove"; return 0; fi
  info "These $what images:"
  printf '%s\n' "$refs" | sed 's/^/      /'
  for r in $refs; do dk_valid_image "$r" && cmd+=" '$r'"; done
  dk_change "Remove $(printf '%s\n' "$refs" | wc -l | tr -d ' ') $what image(s) on ${SSH_DEST}" "$cmd" && ok "removed"
}
run
