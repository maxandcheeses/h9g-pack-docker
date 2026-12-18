#!/usr/bin/env bash
# compose edit (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
if h9g_planning; then
  if [ "${H9G_IN_FILE:-compose}" = env ]; then what="$WORK/.env"; else what=$FILE; fi
  echo "Opens $what in your editor; docker compose checks it on $(dk3_where), and the diff is shown before it is saved."
  h9g_plan "edit $what (the old one kept as $what.homelab-bak)"
  exit 0
fi
[ -t 0 ] && [ -t 1 ] || h9g_refuse "edit opens an editor: it needs a terminal"
if [ "${H9G_IN_FILE:-compose}" = env ]; then
  write_env && info "deploy it with up (U on the compose view)"
  exit 0
fi
start=$(mktemp "${TMPDIR:-/tmp}/homelab-orig.XXXXXX")
ssh_run "cat '$FILE'" >"$start"
if dk_write_compose "$FILE" "$start"; then info "deploy it with up (U on the compose view)"; fi
rm -f "$start"
