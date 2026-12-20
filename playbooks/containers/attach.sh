#!/usr/bin/env bash
# containers attach (playbook.json says what it takes): its main process's
# terminal, docker attach; signals stay here (--sig-proxy=false).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
[ "$STATUS" = running ] || h9g_refuse "$WHAT isn't running ($STATUS): start it first"
info "attached to $WHAT's main process: Ctrl-P Ctrl-Q detaches (with no terminal of its own: Ctrl-C)"
ssh_shell "docker attach --sig-proxy=false --detach-keys=ctrl-p,ctrl-q '$NAME'"
