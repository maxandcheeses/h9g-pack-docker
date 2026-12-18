#!/usr/bin/env bash
# compose rollback (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
base=$(basename "$FILE")
ov=$(basename "$(dk_override_name "$FILE")")
ssh_run "[ -f '$WORK/.homelab/previous/$base' ]" \
  || h9g_refuse "nothing to roll back to: '$STACK' has no files from before its last up (rollback needs two ups through h9g)"
if h9g_planning; then
  echo "The compose file goes back to:"
  ssh_run "diff -u '$FILE' '$WORK/.homelab/previous/$base'" | sed '1,2d' || true
fi
h9g_change "Restore the previous files of '$STACK' and deploy them" \
  "cd '$WORK' && cp '.homelab/previous/$base' '$base' && { if [ -f '.homelab/previous/$ov' ]; then cp '.homelab/previous/$ov' '$ov'; elif [ -f '$ov' ]; then mv '$ov' '$ov.homelab-bak'; fi; } && { [ ! -f .homelab/previous/.env ] || cp -p .homelab/previous/.env .env; } && set -- -f '$base' && { [ ! -f '$ov' ] || set -- \"\$@\" -f '$ov'; } && docker compose -p '$STACK' \"\$@\" up -d --remove-orphans && rm -rf .homelab/deployed && mv .homelab/previous .homelab/deployed"
ok "'$STACK' is back on its previous files"
