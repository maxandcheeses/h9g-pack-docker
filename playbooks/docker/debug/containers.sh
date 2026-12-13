#!/usr/bin/env bash
# @name: Containers
# @description: Every container: state, health, ports, IP addresses
# @flags: [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 60
#
# Every container: state, health, ports, IP addresses. Read-only.

set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dbg_flags "" "$@"
connect
step "Containers"
dk_guest_list_script | ssh_script \
  | awk -F'\t' -v OFS='\t' '{ print "c", $2, $3, $10, $11 }' | dk_table NAME STATE IMAGE ADDRESSES
step "Health and ports"
ssh_run "docker ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"
