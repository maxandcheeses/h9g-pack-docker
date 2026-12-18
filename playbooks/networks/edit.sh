#!/usr/bin/env bash
# networks edit (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
# shellcheck source=fetch.sh
source "$(dirname "$0")/fetch.sh"
net=$(dk3_target network)
fetch "$net"
edit3_want name driver subnet gateway ip-range parent internal attachable label opt
[ "${H9G_IN_DROP:-0}" != 1 ] || NET_ARGS+=(--drop)
edit3_apply network "Edit network '$net' on $(dk3_where)" "${NET_ARGS[@]}"
ok "network '$net' edited"
