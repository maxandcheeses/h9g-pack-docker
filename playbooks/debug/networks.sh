#!/usr/bin/env bash
# debug networks (playbook.json says what it is and takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
step "Networks"
dk_network_list_script | ssh_script | dk_table NAME ID DRIVER SCOPE SUBNET GATEWAY CONTAINERS
