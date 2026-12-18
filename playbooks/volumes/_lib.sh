# shellcheck shell=bash
# What the volumes actions share: the pack's lib/dk.sh, the connection, and
# who uses a volume.
# shellcheck source=../../lib/dk.sh
source "$(dirname "$0")/../../lib/dk.sh"
dk3_connect

# users NAME -> the containers that mount the volume (empty: none).
users() { dk_volume_list_script | ssh_script | awk -F'\t' -v v="$1" '$2 == v { print $5 }'; }

# fetch NAME -> VOL_ARGS: lib/dkedit.py's arguments for it, read into EDIT_DIR.
# shellcheck disable=SC2034  # VOL_ARGS is read by edit.sh and values.sh
fetch() {
  edit_dir
  ssh_run "docker volume inspect '$1'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no volume '$1' on $(dk3_where)"
  ssh_run "ids=\$(docker ps -aq --filter volume='$1'); if [ -n \"\$ids\" ]; then docker inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/users.json" || die "can't read the containers using '$1'"
  ssh_run "ids=\$(docker ps -aq --filter volume='$1' | xargs docker inspect -f '{{.Image}}' 2>/dev/null | sort -u); if [ -n \"\$ids\" ]; then docker image inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/images.json" 2>/dev/null || echo '[]' >"$EDIT_DIR/images.json"
  VOL_ARGS=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users.json" --images "$EDIT_DIR/images.json"
            --copy-image "${H9G_IN_COPY_IMAGE:-alpine:3.20}")
}
