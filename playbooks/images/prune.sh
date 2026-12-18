#!/usr/bin/env bash
# images prune (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
rows=$(dk_image_list_script | ssh_script)
if [ "${H9G_IN_ALL:-0}" = 1 ]; then
  what=unused
  refs=$(printf '%s\n' "$rows" | awk -F'\t' '$6 == "" { print ($2 ~ /<none>/ ? $3 : $2) }')
else
  what=dangling
  refs=$(printf '%s\n' "$rows" | awk -F'\t' '$6 == "" && $2 ~ /<none>/ { print $3 }')
fi
[ -n "$refs" ] || h9g_nothing "No $what images: nothing to remove."
cmd='docker image rm' n=0
for r in $refs; do dk_valid_image "$r" && cmd+=" '$r'" && n=$((n + 1)); done
if h9g_planning; then
  echo "These $what images:"
  printf '%s\n' "$refs" | sed 's/^/  /'
fi
h9g_change "Remove $n $what image(s) on $(dk3_where)" "$cmd"
ok "removed $n image(s)"
