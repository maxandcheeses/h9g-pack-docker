#!/usr/bin/env bash
# volumes prune (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
unused=$(dk_volume_list_script | ssh_script | awk -F'\t' '$5 == "" { print $2 }')
[ -n "$unused" ] || h9g_nothing "Every volume is in use: nothing to remove."
cmd='docker volume rm' n=0
for v in $unused; do dk_valid_name "$v" && cmd+=" '$v'" && n=$((n + 1)); done
if h9g_planning; then
  echo "Unused volumes (their data goes with them):"
  printf '%s\n' "$unused" | sed 's/^/  /'
fi
h9g_change "Remove $n unused volume(s) on $(dk3_where)" "$cmd"
ok "removed $n volume(s)"
