#!/usr/bin/env bash
# @name: Create a new stack
# @description: Create a new stack
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack:new
# @guests: ct
# @terminal: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 100
#
# h9g <host> stack new [STACK]
#
# A new stack <STACKS_DIR>/<NAME>/compose.yaml, written the same way
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='new'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local tmpl
  dk_need_dir
  [ -n "$STACK" ] || ask STACK "New stack name (letters, digits, - _ .)" ""
  dk_valid_name "$STACK" || usage_error "not a stack name: '$STACK'"
  FILE="$DIR/$STACK/compose.yaml" WORK="$DIR/$STACK"
  ! ssh_run "[ -e '$WORK' ]" || die "$WORK already exists: edit that stack instead"
  tmpl=$(mktemp "${TMPDIR:-/tmp}/homelab-new.XXXXXX")
  cat >"$tmpl" <<'YAML'
# A new stack: describe its services, save and quit. h9g checks it
# with `docker compose config` on the host before anything is written.
services:
  app:
    image: nginx:alpine
    restart: unless-stopped
    ports:
      - "8080:80"
YAML
  if write_compose "$FILE" "$tmpl"; then
    rm -f "$tmpl"
    if confirm "Deploy it now (plan, then up)?"; then action_up; fi
  else
    rm -f "$tmpl"
  fi
}
run
