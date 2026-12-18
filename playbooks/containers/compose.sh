#!/usr/bin/env bash
# containers compose (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_compose_of "$NAME" || h9g_refuse "'$NAME' isn't defined by a compose file (no compose project): info shows its settings"
step "$DK_COMPOSE_FILE (compose project $DK_PROJECT)"
ssh_run "cat '$DK_COMPOSE_FILE'" || die "can't read $DK_COMPOSE_FILE on $(dk3_where)"
