# shellcheck shell=bash
# What the images actions share: the pack's lib/dk.sh, the connection, and
# the row's image (a dangling one, <none>:<none>, by its id).
# shellcheck source=../../lib/dk.sh
source "$(dirname "$0")/../../lib/dk.sh"
dk3_connect

# image -> the row's reference: IMAGE, or ID for an untagged image.
image() {
  local ref=${H9G_TARGET:-}
  case "$ref" in *'<none>'*) ref=${H9G_ROW_ID:-} ;; esac
  [ -n "$ref" ] || h9g_refuse "which image? run it on a row"
  dk_valid_image "$ref" || h9g_refuse "not an image reference: $ref"
  printf '%s' "$ref"
}

# users REF -> the containers using it (empty: none).
users() { dk_image_list_script | ssh_script | awk -F'\t' -v i="$1" '$2 == i || $3 == i { print $6 }'; }

# fetch REF -> IMG_ARGS: lib/dkedit.py's arguments for it, read into EDIT_DIR.
# shellcheck disable=SC2034  # IMG_ARGS is read by edit.sh and values.sh
fetch() {
  edit_dir
  ssh_run "docker image inspect '$1'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no image '$1' on $(dk3_where)"
  ssh_run "id=\$(docker image inspect -f '{{.Id}}' '$1'); docker ps -a --format '{{.Names}} {{.Image}}' | while read -r n i; do [ \"\$(docker image inspect -f '{{.Id}}' \"\$i\" 2>/dev/null)\" = \"\$id\" ] && echo \"\$n\"; done; true" \
    >"$EDIT_DIR/users" || die "can't read the containers using $1"
  IMG_ARGS=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users")
}
