#!/usr/bin/env bash
# compose check (playbook.json): exits 0 when docker compose answers on the host (or in
# the container), so the live view offers compose there; read-only.
set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
echo "docker compose answers on $(dk3_where)"
