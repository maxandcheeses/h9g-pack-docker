#!/usr/bin/env bash
# @name: Write a new docker-compose.yaml
# @description: Write a new docker-compose.yaml
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--service NAME] [--image REF] [--restart no|always|unless-stopped|on-failure] [--command CMD] [--publish SPEC]... [--env KEY=VALUE]... [--mount SPEC]... [--replace] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack:new service:new image restart command publish env mount replace
# @guests: ct
# @results: stack, service, compose-file
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 20
#
# h9g <host> compose create [STACK]
#
# Writes <STACKS_DIR>/<STACK>/docker-compose.yaml with one service:
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='create'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  local name target existing work rt c answer
  dk_need_dir
  require_cmd python3
  if [ -z "$STACK" ]; then
    is_interactive || usage_error "create needs --stack NAME"
    ask STACK "New stack name (lowercase letters, digits, - _)" ""
  fi
  [[ $STACK =~ ^[a-z0-9][a-z0-9_-]{0,62}$ ]] || usage_error "--stack: '$STACK' isn't a stack name (lowercase letters, digits, - _)"
  WORK="$DIR/$STACK"
  dk_valid_path "$WORK" || usage_error "--stack: not a safe path: $WORK"
  [ -n "$SERVICE" ] || SERVICE=$STACK
  if [ -z "$IMAGE" ]; then
    is_interactive || usage_error "create needs --image REF"
    ask IMAGE "Image (nginx:1.27, ghcr.io/org/app:2)" ""
    ask SERVICE "Service name" "$SERVICE"
    ask answer "Ports, [IP:]HOST:CONTAINER[/udp] (space-separated, empty for none)" ""
    for c in $answer; do PUBLISH+=("$c"); done
    while :; do
      ask answer "Environment KEY=VALUE (empty when done)" ""
      [ -n "$answer" ] || break
      ENVS+=("$answer")
    done
    ask answer "Mounts, SRC:DST[:ro] (space-separated, empty for none)" ""
    for c in $answer; do MOUNTS+=("$c"); done
  fi

  # The file, made locally: a refusal names its --flag.
  work=$(mktemp -d "${TMPDIR:-/tmp}/homelab-compose.XXXXXX")
  local args=(file --service "$SERVICE" --image "$IMAGE" --restart "$RESTART" --command "$COMMAND")
  for c in ${PUBLISH[@]+"${PUBLISH[@]}"}; do args+=(--publish "$c"); done
  for c in ${ENVS[@]+"${ENVS[@]}"}; do args+=(--env "$c"); done
  for c in ${MOUNTS[@]+"${MOUNTS[@]}"}; do args+=(--mount "$c"); done
  if ! python3 "$LIB/compose.py" "${args[@]}" >"$work/docker-compose.yaml"; then rm -rf "$work"; exit 2; fi

  # Where it goes: a folder's existing compose file is only replaced with --replace.
  existing=$(ssh_run "for f in compose.yaml compose.yml docker-compose.yaml docker-compose.yml; do [ ! -f '$WORK'/\$f ] || { echo \$f; break; }; done")
  name=${existing:-docker-compose.yaml}
  target="$WORK/$name"
  if [ -n "$existing" ] && [ "$REPLACE" = 0 ]; then
    rm -rf "$work"
    die "$target exists: pass --replace (the old one is kept as $name.homelab-bak), or change it with: h9g <host> stack edit $STACK"
  fi

  # Checked on the host before anything is written there.
  rt=$(ssh_run 'mktemp -d /tmp/homelab-check.XXXXXX') || die "can't make a temporary folder on ${DK_WHERE:-$SSH_DEST}"
  dk_valid_path "$rt" || die "unexpected temporary folder on ${DK_WHERE:-$SSH_DEST}: $rt"
  dk_upload "$work/docker-compose.yaml" "$rt/docker-compose.yaml"
  if ! ssh_run "cd '$rt' && docker compose -p '$STACK' config --quiet"; then
    ssh_run "rm -rf '$rt'"; rm -rf "$work"
    die "docker compose rejected it (above): nothing was written"
  fi
  ssh_run "rm -rf '$rt'"

  step "Write $target on ${DK_WHERE:-$SSH_DEST}"
  info "It will run:"
  info "  mkdir -p '$WORK'"
  [ -z "$existing" ] || info "  cp -p '$target' '$target.homelab-bak'"
  info "  (write) $target:"
  sed 's/^/        /' "$work/docker-compose.yaml"
  if ! confirm "Write $target?"; then
    rm -rf "$work"; info "Nothing changed (unattended runs need --yes)."; exit 1
  fi
  ssh_run "mkdir -p '$WORK'" || { rm -rf "$work"; die "can't make $WORK"; }
  if [ -n "$existing" ]; then ssh_run "cp -p '$target' '$target.homelab-bak'" || { rm -rf "$work"; die "couldn't keep the old file: nothing changed"; }; fi
  dk_upload "$work/docker-compose.yaml" "$target"
  rm -rf "$work"
  ok "wrote $target${existing:+ (the old one is $name.homelab-bak)}"
  info "Deploy it with: h9g <host> stack up $STACK${DK_VMID:+ --vmid $DK_VMID}"
  result stack "$STACK"
  result service "$SERVICE"
  result compose-file "$target"
}
run
