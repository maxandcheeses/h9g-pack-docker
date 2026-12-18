#!/usr/bin/env bash
# volumes edit (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
vol=$(dk3_target volume)
fetch "$vol"
edit3_want name driver label opt
edit3_apply volume "Edit volume '$vol' on $(dk3_where)" "${VOL_ARGS[@]}"
ok "volume '$vol' edited"
