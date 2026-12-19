#!/usr/bin/env bash
# volumes json (playbook.json says what it takes): docker's own JSON, for the live view's y.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
vol=$(dk3_target volume)
ssh_run "docker volume inspect '$vol'" || die "no volume '$vol' on $(dk3_where)"
