#!/usr/bin/env bash
# debug unhealthy (playbook.json says what it is and takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
step "Containers that need a look"
ssh_script <<'REMOTE'
bad=$( { docker ps -a --filter health=unhealthy --format '{{.Names}}\t{{.Status}}'
         docker ps -a --filter status=restarting --format '{{.Names}}\t{{.Status}}'
         docker ps -a --filter status=exited --format '{{.Names}}\t{{.Status}}' | grep -v 'Exited (0)'
       } | sort -u )
if [ -n "$bad" ]; then echo "$bad"; else echo "none: everything is running, healthy or exited cleanly"; fi
REMOTE
