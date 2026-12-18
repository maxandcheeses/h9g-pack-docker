#!/usr/bin/env bash
# debug containers (playbook.json says what it is and takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
step "Containers"
dk_guest_list_script | ssh_script \
  | awk -F'\t' -v OFS='\t' '{ print "c", $2, $3, $10, $11 }' | dk_table NAME STATE IMAGE ADDRESSES
step "Health and ports"
ssh_run "docker ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"
