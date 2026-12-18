#!/usr/bin/env bash
# images rm (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
img=$(image)
u=$(users "$img")
[ -z "$u" ] || h9g_refuse "$img is used by: $u (remove those containers first)"
h9g_change "Remove image $img on $(dk3_where)" "docker image rm '$img'"
ok "removed $img"
