#!/usr/bin/env bash
# services scale (playbook.json says what it takes): this many of its
# containers, the others left alone; the compose file isn't changed.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_service
n=${H9G_IN_REPLICAS:?h9g checks --replicas}
case "$n" in ''|*[!0-9]*) h9g_refuse "--replicas: a whole number, not '$n'" ;; esac
h9g_change "Run $n of '$SERVICE' (project '$STACK'; the next compose up goes back to its compose file)" \
  "$(compose up -d --no-deps --no-recreate --scale "'$SERVICE=$n'" "'$SERVICE'")"
ok "'$SERVICE' runs $n"
