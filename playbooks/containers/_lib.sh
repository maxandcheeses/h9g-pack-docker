# shellcheck shell=bash
# shellcheck disable=SC2034  # NAME, WHAT and STATUS are read by the actions
# What the container actions share: the pack's lib/dk.sh, the connection,
# and the row's container (H9G_TARGET), which must exist. An action on the
# host sets DK_ON first: list (a host without docker lists nothing) or host.
# shellcheck source=../../lib/dk.sh
source "$(dirname "$0")/../../lib/dk.sh"
case "${DK_ON:-}" in
  list)
    require_cmd ssh
    choose_ssh_target "Docker host" "" "${DOCKER_SSH_PORT:-22}" "${DOCKER_SSH_USER:-}"
    return 0 ;;
  host) dk3_connect; return 0 ;;
esac
dk3_connect
NAME=$(dk3_target container)
WHAT="container '$NAME'"
# state -> the container's state as the guests table says it: running,
# paused, restarting, else stopped (an unknown one: unknown).
state() {
  local s
  s=$(ssh_run "docker inspect -f '{{.State.Status}}' '$NAME'" 2>/dev/null) || { echo unknown; return 1; }
  case "$s" in running|paused|restarting) echo "$s" ;; *) echo stopped ;; esac
}
STATUS=$(state) || h9g_refuse "no container '$NAME' on $(dk3_where)"

# stop_timeout -> seconds a clean stop waits: --timeout, else
# DOCKER_STOP_TIMEOUT (on Unraid UNRAID_STOP_TIMEOUT), else 120.
stop_timeout() {
  local t=${DOCKER_STOP_TIMEOUT:-}
  [ "${TARGET_PLATFORM:-}" != unraid ] || t=${UNRAID_STOP_TIMEOUT:-$t}
  t=${H9G_IN_TIMEOUT:-${t:-120}}
  case "$t" in ''|*[!0-9]*) h9g_refuse "the stop timeout must be a number of seconds: $t" ;; esac
  printf '%s' "$t"
}
