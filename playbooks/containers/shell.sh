#!/usr/bin/env bash
# containers shell (playbook.json says what it takes): docker exec, as
# --user, in --shell (without one: bash, else sh).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
[ "$STATUS" = running ] || h9g_refuse "$WHAT isn't running ($STATUS): start it first"
shell_inputs
as=""
[ -z "${H9G_IN_USER:-}" ] || as="-u '$H9G_IN_USER' "
if [ -n "${H9G_IN_SHELL:-}" ]; then
  info "$H9G_IN_SHELL in $WHAT${H9G_IN_USER:+ as $H9G_IN_USER} (exit or Ctrl-D to come back)"
  ssh_shell "docker exec -it ${as}'$NAME' '$H9G_IN_SHELL'"
else
  info "shell in $WHAT${H9G_IN_USER:+ as $H9G_IN_USER} (exit or Ctrl-D to come back)"
  ssh_shell "docker exec -it ${as}'$NAME' sh -c 'command -v bash >/dev/null && exec bash || exec sh'"
fi
