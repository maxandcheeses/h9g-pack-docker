# shellcheck shell=bash
# shellcheck disable=SC2034  # NET_ARGS is read by edit.sh and values.sh
# fetch NETWORK -> NET_ARGS: lib/dkedit.py's arguments for it (its inspect and
# its containers'), read into EDIT_DIR. Sourced by edit.sh and values.sh.
NET_ARGS=()
fetch() {
  edit_dir
  ssh_run "docker network inspect '$1'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no network '$1' on $(dk3_where)"
  ssh_run "ids=\$(docker network inspect -f '{{range \$k, \$v := .Containers}}{{\$k}} {{end}}' '$1'); if [ -n \"\$ids\" ]; then docker inspect \$ids; else echo '[]'; fi" \
    >"$EDIT_DIR/users.json" || die "can't read the containers on '$1'"
  NET_ARGS=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users.json")
}
