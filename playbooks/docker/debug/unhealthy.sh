#!/usr/bin/env bash
# @name: Unhealthy containers
# @description: Containers that are unhealthy, restarting or exited with an error
# @flags: [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 70
#
# Containers that are unhealthy, restarting or exited with an error. Read-only.

set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dbg_flags "" "$@"
connect
step "Containers that need a look"
ssh_script <<'REMOTE'
bad=$( { docker ps -a --filter health=unhealthy --format '{{.Names}}\t{{.Status}}'
         docker ps -a --filter status=restarting --format '{{.Names}}\t{{.Status}}'
         docker ps -a --filter status=exited --format '{{.Names}}\t{{.Status}}' | grep -v 'Exited (0)'
       } | sort -u )
if [ -n "$bad" ]; then echo "$bad"; else echo "none: everything is running, healthy or exited cleanly"; fi
REMOTE
