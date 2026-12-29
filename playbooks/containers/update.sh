#!/usr/bin/env bash
# containers update (playbook.json says what it takes): pull the image the
# container was made from. It keeps running the image it was created with,
# so --then-restart re-creates it the way Unraid's Docker page does ("apply
# update": its update_container script, from the container's template, same
# settings). Without it only the image is pulled: the guests table then marks
# the container [new image pulled] until it is re-created. A compose
# container pulls its service's image as the compose file names it now.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
IMAGE=$(ssh_run "docker inspect -f '{{.Config.Image}}' '$NAME'")
dk_valid_image "$IMAGE" || h9g_refuse "$WHAT has no image name docker can pull ($IMAGE)"
UPDATER=/usr/local/emhttp/plugins/dynamix.docker.manager/scripts/update_container
TEMPLATE=/boot/config/plugins/dockerMan/templates-user/my-$NAME.xml
if [ "${H9G_IN_THEN_RESTART:-0}" = 1 ]; then
  ssh_run "[ -x '$UPDATER' ] && [ -f '$TEMPLATE' ]" 2>/dev/null \
    || h9g_refuse "$WHAT wasn't made from an Unraid template ($TEMPLATE): pull its image without --then-restart, or update the compose project it comes from"
  h9g_change "Update $WHAT on $(dk3_where): pull $IMAGE, then re-create it from its Unraid template and start it" "$UPDATER '$NAME'"
  ok "$WHAT is now $(state || true)"
  exit 0
fi
if ! ssh_run "[ -f '$TEMPLATE' ]" 2>/dev/null && compose_of "pull it from its project"; then
  h9g_change "Pull the image of $WHAT on $(dk3_where): service '$SERVICE' of compose project '$PROJECT', as its compose file names it (it keeps running its current image until it is re-created)" \
    "$COMPOSE pull '$SERVICE'"
  ok "pulled; re-create $WHAT to run it"
  exit 0
fi
before=$(ssh_run "docker image inspect -f '{{.Id}}' '$IMAGE' 2>/dev/null || true")
h9g_change "Update $WHAT on $(dk3_where): pull $IMAGE (it keeps running its current image until it is re-created)" "docker pull '$IMAGE'"
after=$(ssh_run "docker image inspect -f '{{.Id}}' '$IMAGE' 2>/dev/null || true")
running=$(ssh_run "docker inspect -f '{{.Image}}' '$NAME' 2>/dev/null || true")
if [ "$before" = "$after" ]; then
  info "Nothing changed: $IMAGE was already the newest."
  [ "$running" = "$after" ] || info "$WHAT still runs an older image: re-create it (edit, or update --then-restart on Unraid) to use $IMAGE"
else
  ok "pulled a new $IMAGE; $WHAT keeps its current image until it is re-created"
fi
