#!/usr/bin/env bash
# containers raw (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_compose_of "$NAME" || h9g_refuse "'$NAME' isn't defined by a file (compose): edit takes every setting"
if h9g_planning; then
  echo "Opens $DK_COMPOSE_FILE (compose project $DK_PROJECT) in your editor; docker compose checks it on $(dk3_where), and the diff is shown before it is saved."
  h9g_plan "edit $DK_COMPOSE_FILE (the old one kept as $DK_COMPOSE_FILE.homelab-bak)"
  exit 0
fi
[ -t 0 ] && [ -t 1 ] || h9g_refuse "raw opens an editor: it needs a terminal"
start=$(mktemp "${TMPDIR:-/tmp}/homelab-orig.XXXXXX")
ssh_run "cat '$DK_COMPOSE_FILE'" >"$start" || { rm -f "$start"; die "can't read $DK_COMPOSE_FILE"; }
if dk_write_compose "$DK_COMPOSE_FILE" "$start"; then info "deploy it with: compose up $DK_PROJECT (U on the compose view)"; fi
rm -f "$start"
