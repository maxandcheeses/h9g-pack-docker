#!/usr/bin/env bash
# containers inspect (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
ssh_run "docker inspect '$NAME'"
