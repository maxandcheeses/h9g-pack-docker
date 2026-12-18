#!/usr/bin/env bash
# images list (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_image_list_script | ssh_script | dk3_rows
