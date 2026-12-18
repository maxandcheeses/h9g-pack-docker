#!/usr/bin/env bash
# volumes inspect (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
vol=$(dk3_target volume)
ssh_run "docker volume inspect -f 'Name:       {{.Name}}
Driver:     {{.Driver}}
Mountpoint: {{.Mountpoint}}
Created:    {{.CreatedAt}}
Labels:{{range \$k, \$v := .Labels}}
  {{\$k}}={{\$v}}{{end}}' '$vol' && printf 'Size:       %s\n' \"\$(du -sh \"\$(docker volume inspect -f '{{.Mountpoint}}' '$vol')\" 2>/dev/null | cut -f1 || echo '?')\"" \
  || die "no volume '$vol' on $(dk3_where)"
printf 'Used by:    %s\n' "$(users "$vol" | sed 's/^$/-/')"
