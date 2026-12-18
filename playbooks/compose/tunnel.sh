#!/usr/bin/env bash
# compose tunnel (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
ov=$(dk_override_name "$FILE")
step "Tunnel of '$STACK' on $(dk3_where)"
if [ -z "$OVERRIDE" ]; then
  info "no override file ($(basename "$ov")): no tunnel"
elif ours "$OVERRIDE"; then
  ok "$(basename "$OVERRIDE") runs a tunnel (written by tunnel-add)"
else
  warn "$(basename "$OVERRIDE") exists but tunnel-add didn't write it"
fi
if has_token; then ok "TUNNEL_TOKEN is set in $WORK/.env"; else info "no TUNNEL_TOKEN in $WORK/.env"; fi
if [ -n "$OVERRIDE" ]; then
  info "Containers:"
  ssh_run "$(compose ps -a)" | sed 's/^/      /' || true
fi
