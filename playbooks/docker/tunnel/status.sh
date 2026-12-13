#!/usr/bin/env bash
# @name: A stack's tunnel
# @description: A stack's tunnel (read-only)
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--token TOKEN] [--service NAME] [--image REF] [--after SERVICE]... [--replace] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: stack
# @guests: ct
# @results: stack, tunnel-service, override-file
# @secrets: token
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 10
#
# h9g <host> tunnel status [STACK]
#
# Whether STACK has a tunnel override, whether its .env holds a
# token (never the token itself), and the tunnel container's state
# (read-only; the default)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='status'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local ov
  dk_need_stack
  ov=$(dk_override_name "$FILE")
  step "Tunnel of '$STACK' on ${DK_WHERE:-$SSH_DEST}"
  if [ -z "$OVERRIDE" ]; then
    info "no override file ($(basename "$ov")): no tunnel"
  elif ours "$OVERRIDE"; then
    ok "$(basename "$OVERRIDE") runs a tunnel (written by tunnel add)"
  else
    warn "$(basename "$OVERRIDE") exists but tunnel add didn't write it"
  fi
  if has_token; then ok "TUNNEL_TOKEN is set in $WORK/.env"; else info "no TUNNEL_TOKEN in $WORK/.env"; fi
  if [ -n "$OVERRIDE" ]; then
    info "Containers:"
    ssh_run "cd '$WORK' && docker compose -p '$STACK' $(dk_compose_files) ps -a" | sed 's/^/      /' || true
  fi
  result stack "$STACK"
}
run
