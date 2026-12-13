#!/usr/bin/env bash
# @name: Change an image's tags
# @description: Change an image's tags
# @args: [IMAGE]
# @flags: [--image REF] [--tag REF]... [--drop] [--values] [--all] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: image tag drop
# @values: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 40
#
# h9g <host> images edit [IMAGE]
#
# Its tags (images themselves can't change): --tag REF once per
# tag it should have; new ones are added (docker tag), missing
# ones removed (docker rmi of that tag only). Removing the last
# tag deletes the image: refused while a container uses it, and
# needs --drop otherwise. --values prints its tags
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='edit'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_image
  edit_dir
  ssh_run "docker image inspect '$IMAGE'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no image '$IMAGE' on ${SSH_DEST}"
  ssh_run "id=\$(docker image inspect -f '{{.Id}}' '$IMAGE'); docker ps -a --format '{{.Names}} {{.Image}}' | while read -r n i; do [ \"\$(docker image inspect -f '{{.Id}}' \"\$i\" 2>/dev/null)\" = \"\$id\" ] && echo \"\$n\"; done; true" \
    >"$EDIT_DIR/users" || die "can't read the containers using $IMAGE"
  local a=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users")
  if [ "$VALUES" = 1 ]; then edit_values image "${a[@]}"; return 0; fi
  edit_has_fields || edit_ask image "${a[@]}"
  edit_has_fields || { info "Nothing changed."; return 0; }
  [ "$DROP" = 0 ] || a+=(--drop)
  edit_apply image "Edit image $IMAGE on ${SSH_DEST}" "${a[@]}"
}
run
