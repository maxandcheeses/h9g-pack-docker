#!/usr/bin/env bash
# containers list (playbook.json says what it takes): the guest rows.
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
DK_ON=list
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_guest_list_script | ssh_script | dk3_rows
