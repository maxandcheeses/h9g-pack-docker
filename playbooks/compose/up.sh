#!/usr/bin/env bash
# compose up (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
! h9g_planning || show_plan
h9g_change "Deploy '$STACK' on $(dk3_where)" "$(up_cmd)"
ok "'$STACK' is up"
