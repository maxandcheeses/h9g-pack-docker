#!/usr/bin/env bash
# @name: Change a network's settings (re-creates it)
# @description: Change a network's settings (re-creates it)
# @args: [NETWORK] [CONTAINER]
# @flags: [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--values] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: network name:new driver subnet gateway ip-range parent internal attachable label opt drop
# @values: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 40
#
# h9g <host> networks edit [NETWORK] [CONTAINER]
#
# Change any of its settings (--name --driver --subnet --gateway
# --ip-range --parent --internal --attachable, lists --label
# and --opt), starting from what it has now. Docker can't
# change a network, so it is re-created: its containers are
# disconnected and reconnected with their fixed addresses
# (a fixed address outside a new subnet needs --drop), and if
# a step fails the old network comes back. Never Docker's own
# networks or a compose project's (stack edit). --values
# prints what it has now
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='edit'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_network
  edit_dir
  ssh_run "docker network inspect '$NETWORK'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no network '$NETWORK' on ${SSH_DEST}"
  ssh_run "ids=\$(docker network inspect -f '{{range \$k, \$v := .Containers}}{{\$k}} {{end}}' '$NETWORK'); if [ -n \"\$ids\" ]; then docker inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/users.json" || die "can't read the containers on '$NETWORK'"
  local a=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users.json")
  if [ "$VALUES" = 1 ]; then edit_values network "${a[@]}"; return 0; fi
  edit_has_fields || edit_ask network "${a[@]}"
  edit_has_fields || { info "Nothing changed."; return 0; }
  [ "$DROP" = 0 ] || a+=(--drop)
  edit_apply network "Edit network '$NETWORK' on ${SSH_DEST}" "${a[@]}"
}
run
