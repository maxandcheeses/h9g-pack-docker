#!/usr/bin/env bash
# debug disk (playbook.json says what it is and takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
step "Docker disk use"
ssh_run "docker system df"
