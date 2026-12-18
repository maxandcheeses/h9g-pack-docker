#!/usr/bin/env bash
# compose new (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dk_need_dir
STACK=$H9G_IN_NAME FILE="$DIR/$H9G_IN_NAME/compose.yaml"
! ssh_run "[ -e '$DIR/$STACK' ]" || h9g_refuse "$DIR/$STACK already exists: edit that stack instead"
if h9g_planning; then
  echo "Opens a new compose file in your editor; docker compose checks it on $(dk3_where) before it is written."
  h9g_plan "write $FILE"
  exit 0
fi
tmpl=$(mktemp "${TMPDIR:-/tmp}/homelab-new.XXXXXX")
cat >"$tmpl" <<'YAML'
# A new compose project: describe its services, save and quit. h9g checks it
# with `docker compose config` on the host before anything is written.
services:
  app:
    image: nginx:alpine
    restart: unless-stopped
    ports:
      - "8080:80"
YAML
if dk_write_compose "$FILE" "$tmpl"; then info "deploy it with up (U on the compose view)"; fi
rm -f "$tmpl"
