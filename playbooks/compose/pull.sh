#!/usr/bin/env bash
# compose pull (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
h9g_change "Pull the images of '$STACK' (nothing running changes until the next up)" "$(compose pull)"
ok "pulled the images of '$STACK'"
