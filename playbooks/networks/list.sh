#!/usr/bin/env bash
# networks list (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_network_list_script | ssh_script | dk3_rows
