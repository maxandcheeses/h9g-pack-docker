#!/usr/bin/env bash
# images edit (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
img=$(image)
fetch "$img"
edit3_want tag
[ "${H9G_IN_DROP:-0}" != 1 ] || IMG_ARGS+=(--drop)
edit3_apply image "Edit the tags of $img on $(dk3_where)" "${IMG_ARGS[@]}"
ok "$img edited"
