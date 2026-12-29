#!/usr/bin/env bash
# containers recreate (playbook.json says what it takes): the container anew,
# with the same settings, on the image its tag names now (containers update
# pulls it). A compose container is re-created by its project, an Unraid
# template container by Unraid's update_container; any other by lib/dkedit.py's
# re-create, which keeps the old one stopped as NAME-homelab-old.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
UPDATER=/usr/local/emhttp/plugins/dynamix.docker.manager/scripts/update_container
TEMPLATE=/boot/config/plugins/dockerMan/templates-user/my-$NAME.xml

if ssh_run "[ -x '$UPDATER' ] && [ -f '$TEMPLATE' ]" 2>/dev/null; then
  h9g_change "Re-create $WHAT on $(dk3_where) from its Unraid template (Unraid's updater pulls its image first)" "$UPDATER '$NAME'"
  ok "$WHAT is now $(state || true)"
  exit 0
fi

meta=$(ssh_run "docker inspect -f '{{index .Config.Labels \"com.docker.compose.project\"}}|{{index .Config.Labels \"com.docker.compose.service\"}}|{{index .Config.Labels \"com.docker.compose.project.working_dir\"}}|{{index .Config.Labels \"com.docker.compose.project.config_files\"}}' '$NAME'")
IFS='|' read -r project service wd files <<<"$meta"
if [ -n "$project" ]; then
  { dk_valid_name "$project" && dk_valid_name "$service" && dk_valid_path "$wd" && [ -n "$files" ]; } \
    || h9g_refuse "$WHAT has unusual compose names or paths: re-create it by hand"
  args=''
  IFS=, read -r -a list <<<"$files"
  for f in "${list[@]}"; do
    case "$f" in /*) ;; *) f=$wd/$f ;; esac
    dk_valid_path "$f" || h9g_refuse "$WHAT comes from a compose file at an unusual path ($f): re-create it by hand"
    args="$args -f '$f'"
  done
  h9g_change "Re-create $WHAT on $(dk3_where): service '$service' of compose project '$project'" \
    "cd '$wd' && docker compose -p '$project'$args up -d --no-deps --force-recreate '$service'"
  ok "$WHAT re-created"
  exit 0
fi

dk_fetch "$NAME"
# the image it has, asked for again: no setting changes, --recreate plans anyway
edit_flag image "$(ssh_run "docker inspect -f '{{.Config.Image}}' '$NAME'")"
edit3_apply container "Re-create $WHAT on $(dk3_where)" "${DK_ARGS[@]}" --recreate
ok "$WHAT re-created"
