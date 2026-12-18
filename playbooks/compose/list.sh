#!/usr/bin/env bash
# compose list (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_stack_list_script "$DIR" | ssh_script | dk3_rows
