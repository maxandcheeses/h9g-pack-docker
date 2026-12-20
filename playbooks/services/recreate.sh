#!/usr/bin/env bash
# services recreate (playbook.json says what it takes): its containers anew,
# from the compose file and the image there now; the other services stay.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_service
h9g_change "Re-create '$SERVICE' of '$STACK'" "$(compose up -d --no-deps --force-recreate "'$SERVICE'")"
ok "'$SERVICE' re-created"
