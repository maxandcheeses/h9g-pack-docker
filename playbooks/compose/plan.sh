#!/usr/bin/env bash
# compose plan (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_stack
show_plan
