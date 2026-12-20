#!/usr/bin/env bash
# services config (playbook.json says what it takes): its part of the
# compose file, as docker compose reads it (the override and .env applied).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
need_service
ssh_run "$(compose config "'$SERVICE'")"
