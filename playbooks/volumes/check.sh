#!/usr/bin/env bash
# volumes check (playbook.json): exits 0 when docker answers on the host (or in
# the container), so the live view offers volumes there; read-only.
set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
echo "docker answers on $(dk3_where)"
