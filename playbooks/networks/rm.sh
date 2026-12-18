#!/usr/bin/env bash
# networks rm (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
net=$(dk3_target network)
case "$net" in bridge|host|none) h9g_refuse "'$net' is one of Docker's own networks: it can't be removed" ;; esac
users=$(ssh_run "docker network inspect -f '{{range .Containers}}{{.Name}} {{end}}' '$net'") \
  || h9g_refuse "no network '$net' on $(dk3_where)"
[ -z "${users// /}" ] || h9g_refuse "network '$net' is in use by: $users(disconnect them first)"
h9g_change "Remove network '$net' on $(dk3_where)" "docker network rm '$net'"
ok "network '$net' removed"
