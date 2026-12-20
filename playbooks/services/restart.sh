#!/usr/bin/env bash
# services restart (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_service
h9g_change "Restart '$SERVICE' of '$STACK'" "$(compose restart "'$SERVICE'")"
ok "'$SERVICE' restarted"
