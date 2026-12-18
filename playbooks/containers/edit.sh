#!/usr/bin/env bash
# containers edit (playbook.json says what it takes; docs/STANDARD.md §7.8).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_fetch "$NAME"
edit3_want name image command entrypoint restart cpus memory publish env mount net label hostname run-as \
  device cap-add cap-drop privileged log-driver log-opt health-cmd
[ "${H9G_IN_DROP:-0}" != 1 ] || DK_ARGS+=(--drop)
edit3_apply container "Edit $WHAT on $(dk3_where)" "${DK_ARGS[@]}"
ok "$WHAT edited"
