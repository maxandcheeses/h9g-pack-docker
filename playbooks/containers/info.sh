#!/usr/bin/env bash
# containers info (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
echo "$WHAT on $(dk3_where) is $STATUS"
dk_describe "$NAME"
