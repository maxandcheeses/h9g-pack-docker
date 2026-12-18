#!/usr/bin/env bash
# compose create (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
require_cmd python3
dk_need_dir
STACK=$H9G_IN_NAME SERVICE=${H9G_IN_SERVICE:-$H9G_IN_NAME} WORK="$DIR/$H9G_IN_NAME"
dk_valid_path "$WORK" || h9g_refuse "--name: not a safe path: $WORK"

# The file, made locally (the pack's lib/compose.py): a refusal names its --flag.
work=$(mktemp -d "${TMPDIR:-/tmp}/homelab-compose.XXXXXX")
trap 'rm -rf "$work"' EXIT
args=(file --service "$SERVICE" --image "$H9G_IN_IMAGE" --restart "${H9G_IN_RESTART:-unless-stopped}"
      --command "${H9G_IN_COMMAND:-}")
while IFS= read -r c; do [ -z "$c" ] || args+=(--publish "$c"); done <<<"${H9G_IN_PUBLISH:-}"
while IFS= read -r c; do [ -z "$c" ] || args+=(--env "$c"); done <<<"${H9G_IN_ENV:-}"
while IFS= read -r c; do [ -z "$c" ] || args+=(--mount "$c"); done <<<"${H9G_IN_MOUNT:-}"
python3 "$DK_LIB/compose.py" "${args[@]}" >"$work/docker-compose.yaml" || exit 2

# Where it goes: a folder's compose file is only replaced with --replace.
existing=$(ssh_run "for f in compose.yaml compose.yml docker-compose.yaml docker-compose.yml; do [ ! -f '$WORK'/\$f ] || { echo \$f; break; }; done")
name=${existing:-docker-compose.yaml}
target="$WORK/$name"
if [ -n "$existing" ] && [ "${H9G_IN_REPLACE:-0}" != 1 ]; then
  h9g_refuse "$target exists: pass --replace (the old one is kept as $name.homelab-bak), or edit that project (e)"
fi

# Checked on the host before anything is written there (both phases).
rt=$(ssh_run 'mktemp -d /tmp/homelab-check.XXXXXX') || die "can't make a temporary folder on $(dk3_where)"
dk_valid_path "$rt" || die "unexpected temporary folder on $(dk3_where): $rt"
dk_upload "$work/docker-compose.yaml" "$rt/docker-compose.yaml"
if ! ssh_run "cd '$rt' && docker compose -p '$STACK' config --quiet"; then
  ssh_run "rm -rf '$rt'"
  h9g_refuse "docker compose rejected it (above): nothing was written"
fi
ssh_run "rm -rf '$rt'"

if h9g_planning; then
  echo "Write $target on $(dk3_where):"
  sed 's/^/  /' "$work/docker-compose.yaml"
  h9g_plan "mkdir -p '$WORK'"
  [ -z "$existing" ] || h9g_plan "cp -p '$target' '$target.homelab-bak'"
  h9g_plan "(write) $target"
  exit 0
fi
ssh_run "mkdir -p '$WORK'" || die "can't make $WORK"
if [ -n "$existing" ]; then ssh_run "cp -p '$target' '$target.homelab-bak'" || die "couldn't keep the old file: nothing changed"; fi
dk_upload "$work/docker-compose.yaml" "$target"
ok "wrote $target${existing:+ (the old one is $name.homelab-bak)}"
info "deploy it with up (U on the compose view)"
h9g_result project "$STACK"
h9g_result service "$SERVICE"
h9g_result compose-file "$target"
