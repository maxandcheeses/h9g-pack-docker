#!/usr/bin/env bash
# containers check (playbook.json): exits 0 when docker answers on the host;
# read-only.
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
DK_ON=host
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
echo "docker answers on $(dk3_where)"
