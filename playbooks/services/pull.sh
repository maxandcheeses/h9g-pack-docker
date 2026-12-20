#!/usr/bin/env bash
# services pull (playbook.json says what it takes): nothing running changes.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_service
h9g_change "Pull the image of '$SERVICE' of '$STACK' (re-create it to use it)" "$(compose pull "'$SERVICE'")"
ok "pulled; re-create '$SERVICE' to run it"
