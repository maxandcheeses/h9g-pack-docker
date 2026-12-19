#!/usr/bin/env bash
# images json (playbook.json says what it takes): docker's own JSON, for the live view's y.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
img=$(image)
ssh_run "docker image inspect '$img'" || die "no image '$img' on $(dk3_where)"
