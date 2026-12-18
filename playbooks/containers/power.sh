#!/usr/bin/env bash
# containers start|shutdown|stop|reboot|reset (playbook.json says what each
# takes): the guest verbs (docs/STANDARD.md §7.1), each only where it fits
# the container's state (start a stopped one; stop or restart a running one).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
verb=${H9G_ACTION##*/}   # the action's id: docker:containers/start
case "$verb" in
  start) [ "$STATUS" = stopped ] || h9g_nothing "Nothing to change: $WHAT is already $STATUS." ;;
  shutdown|stop) [ "$STATUS" != stopped ] || h9g_nothing "Nothing to change: $WHAT is already stopped." ;;
  *) [ "$STATUS" != stopped ] || h9g_refuse "can't $verb $WHAT: it is stopped (start it)" ;;
esac
t=$(stop_timeout)
killed=''
[ "${H9G_IN_FORCE:-0}" != 1 ] || killed=', then kill it'
stop_clean() {   # docker stop -t, then (--force) docker kill if it is still up
  if [ "${H9G_IN_FORCE:-0}" = 1 ]; then
    printf "docker stop -t %s '%s' >/dev/null || true; [ \"\$(docker inspect -f '{{.State.Running}}' '%s')\" = false ] || docker kill '%s' >/dev/null" \
      "$t" "$NAME" "$NAME" "$NAME"
  else
    printf "docker stop -t %s '%s' >/dev/null" "$t" "$NAME"
  fi
}
case "$verb" in
  start)    desc="Start $WHAT"; cmd="docker start '$NAME' >/dev/null" ;;
  shutdown) desc="Shut down $WHAT (waiting up to ${t}s$killed)"; cmd=$(stop_clean) ;;
  stop)     desc="Stop $WHAT now (kill)"; cmd="docker kill '$NAME' >/dev/null" ;;
  reboot)
    if [ "${H9G_IN_FORCE:-0}" = 1 ]; then
      desc="Restart $WHAT: a clean stop (killed after ${t}s), then start"; cmd="$(stop_clean) && docker start '$NAME' >/dev/null"
    else
      desc="Restart $WHAT (docker restart, waiting up to ${t}s)"; cmd="docker restart -t $t '$NAME' >/dev/null"
    fi ;;
  reset)    desc="Reset $WHAT: kill it, then start it"; cmd="docker kill '$NAME' >/dev/null && docker start '$NAME' >/dev/null" ;;
  *) h9g_refuse "not a guest verb: $verb" ;;
esac
h9g_change "$desc on $(dk3_where)" "$cmd"
ok "$WHAT is now $(state || true)"
