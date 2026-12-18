#!/usr/bin/env bash
# volumes rm (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
vol=$(dk3_target volume)
u=$(users "$vol")
[ -z "$u" ] || h9g_refuse "volume '$vol' is used by: $u (remove those containers first)"
h9g_change "Remove volume '$vol' and all its data on $(dk3_where)" "docker volume rm '$vol'"
ok "volume '$vol' removed"
