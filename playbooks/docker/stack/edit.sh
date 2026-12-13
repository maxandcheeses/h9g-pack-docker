#!/usr/bin/env bash
# @name: Edit a stack's compose file or .env
# @description: Edit a stack's compose file or .env
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack file
# @guests: ct
# @terminal: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 90
#
# h9g <host> stack edit [STACK]
#
# Opens its compose file (or with --file env, its .env) in
# $EDITOR here, checks it on the host, shows the diff and asks
# before saving; then offers `up`
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='edit'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local local_copy
  need_stack
  if [ "$WHICH" = env ]; then
    if write_env && confirm "Deploy with it now (plan, then up)?"; then action_up; fi
    return 0
  fi
  local_copy=$(mktemp "${TMPDIR:-/tmp}/homelab-orig.XXXXXX")
  ssh_run "cat '$FILE'" >"$local_copy"
  if write_compose "$FILE" "$local_copy"; then
    rm -f "$local_copy"
    if confirm "Deploy the new version now (plan, then up)?"; then action_up; fi
  else
    rm -f "$local_copy"
  fi
}
run
