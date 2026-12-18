#!/usr/bin/env bash
# containers rollback (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
edit_dir
ssh_run "docker inspect '$NAME'" >"$EDIT_DIR/inspect.json"
ssh_run "docker inspect '$NAME-homelab-old'" >"$EDIT_DIR/kept.json" 2>/dev/null || echo '[]' >"$EDIT_DIR/kept.json"
edit3_rollback "Roll back $WHAT on $(dk3_where)" --inspect "$EDIT_DIR/inspect.json" --kept "$EDIT_DIR/kept.json"
ok "$WHAT rolled back (the one it replaced is $NAME-homelab-old)"
