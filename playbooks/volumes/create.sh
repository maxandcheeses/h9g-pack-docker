#!/usr/bin/env bash
# volumes create (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
NAME=$H9G_IN_NAME DRIVER=${H9G_IN_DRIVER:-local}
if ssh_run "docker volume inspect '$NAME'" >/dev/null 2>&1; then h9g_refuse "there is already a volume '$NAME' on $(dk3_where)"; fi
h9g_change "Create volume '$NAME' on $(dk3_where)" "docker volume create --driver $DRIVER '$NAME'"
ok "volume '$NAME' created"
