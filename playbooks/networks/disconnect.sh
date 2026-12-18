#!/usr/bin/env bash
# networks disconnect (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
net=$(dk3_target network) ctr=$H9G_IN_CONTAINER
h9g_change "Disconnect '$ctr' from '$net' on $(dk3_where)" "docker network disconnect '$net' '$ctr'"
ok "'$ctr' left '$net'"
