#!/usr/bin/env bash
# debug events (playbook.json says what it is and takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
step "Engine events, last hour"
ssh_run "docker events --since 1h --until 0s --format '{{.Time}} {{.Type}} {{.Action}} {{.Actor.Attributes.name}}' | tail -n ${DBG_LINES}"
