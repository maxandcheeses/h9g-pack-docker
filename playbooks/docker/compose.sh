#!/usr/bin/env bash
# @name: Compose file
# @description: Write a stack's docker-compose.yaml from a few answers: image, ports, environment, mounts
# @kind: actions
# @guests: ct
# @args: [show|create] [STACK]
# @flags: [--action show|create] [--stack NAME] [--dir PATH] [--vmid ID] [--service NAME] [--image REF] [--restart no|always|unless-stopped|on-failure] [--command CMD] [--publish SPEC]... [--env KEY=VALUE]... [--mount SPEC]... [--replace] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: show=stack; create=stack:new service:new image restart command publish env mount replace
# @results: stack, service, compose-file
# @tags: docker, compose, stack, yaml, new, create, service
#
# h9g <host> compose [show|create] [STACK]
#
#   show     a stack's compose file, and its override file when it has one
#            (read-only; the default)
#   create   writes <STACKS_DIR>/<STACK>/docker-compose.yaml with one service:
#              --service NAME   [the stack's name]
#              --image REF      nginx:1.27, ghcr.io/org/app:2 (asked when missing)
#              --restart R      no, always, unless-stopped, on-failure [unless-stopped]
#              --command CMD    the container's command (optional)
#              --publish SPEC   [IP:]HOST:CONTAINER[/udp], once per port (8080:80)
#              --env KEY=VALUE  once per variable ($ is kept literally: $$)
#              --mount SPEC     SRC:DST[:ro], once per mount: ./data:/data
#                               (beside the compose file), /srv/media:/media:ro,
#                               or a named volume (data:/data, declared for you)
#            The file is made locally (lib/compose.py), checked on the host
#            with `docker compose config`, shown, and written after a y/n.
#            A stack folder that already has a compose file is refused unless
#            --replace (the old file is kept as <file>.homelab-bak).
#            Nothing is deployed: h9g <host> stack up STACK does that.
#
# On a Proxmox host, --vmid ID works inside that container (running, with
# Docker: proxmox/ct-docker install) through `pct exec`; its stacks live in
# <PREFIX>_CT_STACKS_DIR or PVE_CT_STACKS_DIR (default /opt/stacks).
# The stacks directory comes from <PREFIX>_STACKS_DIR for the host's setting,
# or --dir. Stack names are lowercase (Compose's project names). Unattended
# runs need --stack, --image and --yes. --list prints the stacks (§9 rows).
# Afterwards it reports `result` rows (stack, service, compose-file) for
# chains: docker/tunnel add can take the stack next.

set -euo pipefail
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../.." && pwd)/lib}
# shellcheck source=../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../lib/docker.sh
source "$LIB/docker.sh"

# shellcheck disable=SC2034  # read by action_menu (lib/common.sh)
ACTIONS=(
  "show|A stack's compose files (read-only)"
  "create|Write a new docker-compose.yaml"
)

ACTION='' STACK='' DIR='' SERVICE='' IMAGE='' RESTART=unless-stopped COMMAND='' REPLACE=0 LIST=0
PUBLISH=() ENVS=() MOUNTS=() words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --stack) need_value "$@"; shift; STACK=$1 ;;
    --dir) need_value "$@"; shift; DIR=$1 ;;
    --vmid) need_value "$@"; shift; DK_VMID=$1 ;;
    --service) need_value "$@"; shift; SERVICE=$1 ;;
    --image) need_value "$@"; shift; IMAGE=$1 ;;
    --restart) need_value "$@"; shift; RESTART=$1 ;;
    --command) need_arg "$@"; shift; COMMAND=$1 ;;
    --publish) need_arg "$@"; shift; [ -z "$1" ] || PUBLISH+=("$1") ;;
    --env) need_arg "$@"; shift; [ -z "$1" ] || ENVS+=("$1") ;;
    --mount) need_arg "$@"; shift; [ -z "$1" ] || MOUNTS+=("$1") ;;
    --replace) REPLACE=1 ;;
    --list) LIST=1 ;;
    --host) need_value "$@"; shift; TARGET_HOST=$1 ;;
    --port) need_value "$@"; shift; TARGET_PORT=$1 ;;
    --user) need_value "$@"; shift; TARGET_USER=$1 ;;
    --ssh-alias) need_value "$@"; shift; TARGET_ALIAS=$1 ;;
    --yes|-y) export HOMELAB_ASSUME_YES=1 ;;
    -h|--help) show_help "$0"; exit 0 ;;
    -*) usage_error "unknown argument: $1 (try --help)" ;;
    *) words+=("$1") ;;
  esac
  shift
done
set -- ${words[@]+"${words[@]}"}
if [ $# -gt 0 ] && [ -z "$ACTION" ]; then
  case " $(action_ids)" in *" $1 "*) ACTION=$1; shift ;; esac
fi
if [ $# -gt 0 ] && [ -z "$STACK" ]; then STACK=$1; shift; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
action_check "$ACTION"
[ -z "$STACK" ] || dk_valid_name "$STACK" || usage_error "--stack: not a stack name: $STACK"
case "$RESTART" in no|always|unless-stopped|on-failure) ;; *) usage_error "--restart must be no, always, unless-stopped or on-failure: $RESTART" ;; esac
dk_stacks_dir

dk_target
dk_compose_require
if [ "$LIST" = 1 ]; then dk_stack_list_script "$DIR" | ssh_script; exit 0; fi
FILE='' WORK='' OVERRIDE=''

action_show() {
  dk_need_stack
  step "$FILE on ${DK_WHERE:-$SSH_DEST}"
  ssh_run "cat '$FILE'" | sed 's/^/    /'
  if [ -n "$OVERRIDE" ]; then
    step "$OVERRIDE (its override)"
    ssh_run "cat '$OVERRIDE'" | sed 's/^/    /'
  fi
  result stack "$STACK"
  result compose-file "$FILE"
}

action_create() {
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

action_menu "$ACTION" show
