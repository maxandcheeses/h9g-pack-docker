#!/usr/bin/env bash
# networks json (playbook.json says what it takes): docker's own JSON, for the live view's y.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
net=$(dk3_target network)
ssh_run "docker network inspect '$net'" || die "no network '$net' on $(dk3_where)"
