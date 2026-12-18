#!/usr/bin/env bash
# networks connect (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
net=$(dk3_target network) ctr=$H9G_IN_CONTAINER IP=${H9G_IN_IP:-}
h9g_change "Connect '$ctr' to '$net' on $(dk3_where)" "docker network connect${IP:+ --ip $IP} '$net' '$ctr'"
ok "'$ctr' is on '$net'"
