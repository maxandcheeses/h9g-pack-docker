#!/usr/bin/env bash
# @name: Engine events
# @description: The engine's events in the last hour
# @flags: [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--lines N]
# @asks: lines
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 100
#
# The engine's events in the last hour. Read-only.

set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dbg_flags "lines" "$@"
connect
step "Engine events, last hour"
ssh_run "docker events --since 1h --until 0s --format '{{.Time}} {{.Type}} {{.Action}} {{.Actor.Attributes.name}}' | tail -n ${DBG_LINES:-100}"
