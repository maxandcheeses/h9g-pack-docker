#!/usr/bin/env bash
# containers events (playbook.json says what it takes; h9g STANDARD.md
# §7.12): docker events for containers, networks, volumes and images, the
# last ten minutes and then as they come, as events rows.
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
DK_ON=host
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
fmt='{{.TimeNano}}{{"\t"}}{{.Type}}{{"\t"}}{{.Action}}{{"\t"}}{{.Actor.ID}}{{"\t"}}{{index .Actor.Attributes "name"}}{{"\t"}}{{index .Actor.Attributes "exitCode"}}'
ssh_follow "docker events --since 10m --format '$fmt'" | awk -F'\t' '
  NF < 4 { next }                                        # the heartbeat, or not an event
  { type = $2; act = $3; id = $4; name = $5; code = $6; obj = name
    if (type == "container") {
      if (act ~ /^(exec_|attach|detach|resize|top|copy|archive-path|extract-to-dir|commit|export)/) next
    } else if (type == "network") { if (obj == "") obj = id }
    else if (type == "volume") obj = id
    else if (type == "image") { if (id !~ /^sha256:/) obj = id }
    else next
    lvl = "info"; msg = type " " act
    if (act == "oom") { lvl = "error"; msg = "out of memory" }
    else if (act == "die") { msg = "exited " (code == "" ? "?" : code); if (code != "" && code != "0") lvl = "warn" }
    else if (act ~ /^health_status: /) { sub(/^health_status: /, "", act); msg = "health: " act; if (act == "unhealthy") lvl = "warn" }
    gsub(/[\t\n]/, " ", msg)
    printf "::h9g row\t%.3f\t%s\t%s\t%s\t%s\t%s\n", $1 / 1e9, type, obj, act, lvl, msg
    fflush()
  }'
