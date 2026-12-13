#!/usr/bin/env bash
# @name: Change a volume's name, driver, labels or options (copies its data)
# @description: Change a volume's name, driver, labels or options (copies its data)
# @args: [VOLUME]
# @flags: [--volume NAME] [--driver NAME] [--name NEW] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--copy-image IMAGE] [--values] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: volume name:new driver label opt
# @values: true
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 40
#
# h9g <host> volumes edit [VOLUME]
#
# Its name, driver, labels or options (--name --driver, lists
# --label and --opt). Docker can't change a volume, so a new one
# is made and the data copied with a throwaway container
# (--copy-image, default alpine:3.20); containers using it are
# stopped, removed and created again unchanged but for the
# volume. A new name keeps the old volume; the same name keeps a
# copy as NAME-homelab-old. If a step fails, the containers are
# put back as they were. --values prints what it has now
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='edit'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_volume
  edit_dir
  ssh_run "docker volume inspect '$VOLUME'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no volume '$VOLUME' on ${SSH_DEST}"
  ssh_run "ids=\$(docker ps -aq --filter volume='$VOLUME'); if [ -n \"\$ids\" ]; then docker inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/users.json" || die "can't read the containers using '$VOLUME'"
  ssh_run "ids=\$(docker ps -aq --filter volume='$VOLUME' | xargs docker inspect -f '{{.Image}}' 2>/dev/null | sort -u); if [ -n \"\$ids\" ]; then docker image inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/images.json" 2>/dev/null || echo '[]' >"$EDIT_DIR/images.json"
  local a=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users.json" --images "$EDIT_DIR/images.json" --copy-image "$COPY_IMAGE")
  if [ "$VALUES" = 1 ]; then edit_values volume "${a[@]}"; return 0; fi
  edit_has_fields || edit_ask volume "${a[@]}"
  edit_has_fields || { info "Nothing changed."; return 0; }
  edit_apply volume "Edit volume '$VOLUME' on ${SSH_DEST}" "${a[@]}"
}
run
