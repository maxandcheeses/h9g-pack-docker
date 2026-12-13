#!/usr/bin/env bash
# @name: Networks
# @description: Networks with their subnets and containers
# @flags: [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 80
#
# Networks with their subnets and containers. Read-only.

set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dbg_flags "" "$@"
connect
step "Networks"
dk_network_list_script | ssh_script | dk_table NAME ID DRIVER SCOPE SUBNET GATEWAY CONTAINERS
