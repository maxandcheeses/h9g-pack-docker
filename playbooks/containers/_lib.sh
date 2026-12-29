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

# compose_of HINT -> 1 for a container compose didn't make; else PROJECT,
# SERVICE and COMPOSE: the command line for its project, from its folder (so
# .env applies) with the files its labels name. Refuses (HINT: what to do
# instead) unusual names or paths.
PROJECT='' SERVICE='' COMPOSE=''
compose_of() {
  local meta wd files f list
  meta=$(ssh_run "docker inspect -f '{{index .Config.Labels \"com.docker.compose.project\"}}|{{index .Config.Labels \"com.docker.compose.service\"}}|{{index .Config.Labels \"com.docker.compose.project.working_dir\"}}|{{index .Config.Labels \"com.docker.compose.project.config_files\"}}' '$NAME'")
  IFS='|' read -r PROJECT SERVICE wd files <<<"$meta"
  [ -n "$PROJECT" ] || return 1
  { dk_valid_name "$PROJECT" && dk_valid_name "$SERVICE" && dk_valid_path "$wd" && [ -n "$files" ]; } \
    || h9g_refuse "$WHAT has unusual compose names or paths: $1"
  COMPOSE="cd '$wd' && docker compose -p '$PROJECT'"
  IFS=, read -r -a list <<<"$files"
  for f in "${list[@]}"; do
    case "$f" in /*) ;; *) f=$wd/$f ;; esac
    dk_valid_path "$f" || h9g_refuse "$WHAT comes from a compose file at an unusual path ($f): $1"
    COMPOSE="$COMPOSE -f '$f'"
  done
}
