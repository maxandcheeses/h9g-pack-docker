#!/usr/bin/env bash
# networks values (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
# shellcheck source=fetch.sh
source "$(dirname "$0")/fetch.sh"
fetch "$(dk3_target network)"
edit3_values network "${NET_ARGS[@]}"
