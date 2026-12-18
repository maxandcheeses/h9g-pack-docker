#!/usr/bin/env bash
# compose tunnel-remove (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
[ -n "$OVERRIDE" ] || h9g_nothing "'$STACK' has no override file: nothing to remove."
ours "$OVERRIDE" || h9g_refuse "$OVERRIDE wasn't written by tunnel-add: change it with an editor instead"
h9g_change "Move the tunnel override of '$STACK' aside (TUNNEL_TOKEN stays in .env; nothing running changes until up)" \
  "mv '$OVERRIDE' '$OVERRIDE.homelab-bak'"
ok "moved to $OVERRIDE.homelab-bak; deploy with up (U on the compose view)"
