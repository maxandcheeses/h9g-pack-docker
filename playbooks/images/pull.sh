#!/usr/bin/env bash
# images pull (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
img=$H9G_IN_IMAGE
case "$img" in -*) h9g_refuse "not an image reference: $img" ;; esac
h9g_change "Pull $img on $(dk3_where) (running containers keep their image until re-created)" "docker pull '$img'"
ok "pulled $img"
