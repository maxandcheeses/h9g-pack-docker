#!/usr/bin/env bash
# @name: Inspect a volume
# @description: Inspect a volume (read-only)
# @args: [VOLUME]
# @flags: [--volume NAME] [--driver NAME] [--name NEW] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--copy-image IMAGE] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: volume
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 20
#
# h9g <host> volumes inspect [VOLUME]
#
# One volume: driver, mountpoint, size, labels, users (read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='inspect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_volume
  ssh_run "docker volume inspect -f 'Name:       {{.Name}}
Driver:     {{.Driver}}
Mountpoint: {{.Mountpoint}}
Created:    {{.CreatedAt}}
Labels:{{range \$k, \$v := .Labels}}
  {{\$k}}={{\$v}}{{end}}' '$VOLUME' && printf 'Size:       %s\n' \"\$(du -sh \"\$(docker volume inspect -f '{{.Mountpoint}}' '$VOLUME')\" 2>/dev/null | cut -f1 || echo '?')\""
  printf 'Used by:    %s\n' "$(users "$VOLUME" | sed 's/^$/-/')"
}
run
