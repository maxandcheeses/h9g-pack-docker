#!/usr/bin/env bash
# volumes list (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_volume_list_script | ssh_script | dk3_rows
