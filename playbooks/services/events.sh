#!/usr/bin/env bash
# services events (playbook.json says what it takes; h9g STANDARD.md §7.12,
# §7.2.5): docker events for the project's containers, the last ten minutes
# and then as they come, each as an event of its service.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
fmt='{{.TimeNano}}{{"\t"}}{{.Action}}{{"\t"}}{{index .Actor.Attributes "com.docker.compose.service"}}{{"\t"}}{{index .Actor.Attributes "exitCode"}}'
ssh_follow "docker events --since 10m --filter type=container --filter 'label=com.docker.compose.project=$STACK' --format '$fmt'" | awk -F'\t' '
  NF < 3 || $3 == "" { next }                            # the heartbeat, or not one of its services
  { act = $2; code = $4
    if (act ~ /^(exec_|attach|detach|resize|top|copy|archive-path|extract-to-dir|commit|export)/) next
    lvl = "info"; msg = "container " act
    if (act == "oom") { lvl = "error"; msg = "out of memory" }
    else if (act == "die") { msg = "exited " (code == "" ? "?" : code); if (code != "" && code != "0") lvl = "warn" }
    else if (act ~ /^health_status: /) { sub(/^health_status: /, "", act); msg = "health: " act; if (act == "unhealthy") lvl = "warn" }
    gsub(/[\t\n]/, " ", msg)
    printf "::h9g row\t%.3f\tservice\t%s\t%s\t%s\t%s\n", $1 / 1e9, $3, act, lvl, msg
    fflush()
  }'
