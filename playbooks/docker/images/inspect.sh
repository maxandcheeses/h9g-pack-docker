#!/usr/bin/env bash
# @name: Inspect an image
# @description: Inspect an image (read-only)
# @args: [IMAGE]
# @flags: [--image REF] [--tag REF]... [--drop] [--all] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: image
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 20
#
# h9g <host> images inspect [IMAGE]
#
# One image: tags, digest, platform, ports, volumes, users (read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='inspect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_image
  ssh_run "docker image inspect -f 'Id:       {{.Id}}
Tags:     {{range .RepoTags}}{{.}} {{end}}
Digests:  {{range .RepoDigests}}{{.}} {{end}}
Created:  {{.Created}}
Platform: {{.Os}}/{{.Architecture}}
Size:     {{.Size}} bytes
Ports:    {{range \$p, \$v := index .Config \"ExposedPorts\"}}{{\$p}} {{end}}
Volumes:  {{range \$p, \$v := index .Config \"Volumes\"}}{{\$p}} {{end}}
Cmd:      {{json .Config.Cmd}}' '$IMAGE'"
  printf 'Used by:  %s\n' "$(dk_image_list_script | ssh_script | awk -F'\t' -v i="$IMAGE" '$2 == i || $3 == i { print ($6 == "" ? "-" : $6) }')"
}
run
