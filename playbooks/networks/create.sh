#!/usr/bin/env bash
# networks create (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
NAME=$H9G_IN_NAME DRIVER=${H9G_IN_DRIVER:-bridge} SUBNET=${H9G_IN_SUBNET:-} GATEWAY=${H9G_IN_GATEWAY:-} PARENT=${H9G_IN_PARENT:-}
if [ "$DRIVER" != bridge ] && [ -z "$PARENT" ]; then h9g_refuse "$DRIVER needs --parent (the host interface, e.g. eth0)"; fi
[ -z "$GATEWAY" ] || [ -n "$SUBNET" ] || h9g_refuse "--gateway needs --subnet"
if ssh_run "docker network inspect '$NAME'" >/dev/null 2>&1; then h9g_refuse "there is already a network '$NAME' on $(dk3_where)"; fi
cmd="docker network create --driver $DRIVER"
[ -z "$SUBNET" ] || cmd+=" --subnet $SUBNET"
[ -z "$GATEWAY" ] || cmd+=" --gateway $GATEWAY"
[ -z "$PARENT" ] || cmd+=" -o parent=$PARENT"
cmd+=" '$NAME'"
h9g_change "Create network '$NAME' on $(dk3_where)" "$cmd"
ok "network '$NAME' created"
