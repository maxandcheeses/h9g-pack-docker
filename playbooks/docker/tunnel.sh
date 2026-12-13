#!/usr/bin/env bash
# @name: Cloudflare Tunnel
# @description: Add a Cloudflare Tunnel (cloudflared) to a stack as its docker-compose.override.yaml
# @kind: actions
# @guests: ct
# @args: [status|add|remove] [STACK]
# @flags: [--action status|add|remove] [--stack NAME] [--dir PATH] [--vmid ID] [--token TOKEN] [--service NAME] [--image REF] [--after SERVICE]... [--replace] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: status=stack; add=stack token service image after replace; remove=stack
# @secrets: token
# @results: stack, tunnel-service, override-file
# @tags: docker, compose, stack, cloudflare, cloudflared, tunnel, override, expose
#
# h9g <host> tunnel [status|add|remove] [STACK]
#
#   status   whether STACK has a tunnel override, whether its .env holds a
#            token (never the token itself), and the tunnel container's state
#            (read-only; the default)
#   add      writes the override file Compose pairs with the stack's compose
#            file (docker-compose.yaml -> docker-compose.override.yaml) with
#            one service running `cloudflared tunnel run`:
#              --token TOKEN     the tunnel's token (Cloudflare dashboard:
#                                Networks > Tunnels > the tunnel > Docker).
#                                It goes only into the stack's .env as
#                                TUNNEL_TOKEN (mode 600) and is never printed;
#                                leave it out to keep the one already there
#              --service NAME    [cloudflared]
#              --image REF       [cloudflare/cloudflared:latest]
#              --after SERVICE   start after this service, once per service
#            Both files are checked on the host with `docker compose config`,
#            the plan is shown, and they're written after a y/n; the old ones
#            are kept as <file>.homelab-bak. An override file this playbook
#            didn't write is refused unless --replace.
#   remove   moves the tunnel override aside (<file>.homelab-bak); TUNNEL_TOKEN
#            stays in .env. Neither changes what runs until `stack up`.
#
# Then in the Cloudflare dashboard, give the tunnel a public hostname whose
# service is a stack service by name, e.g. http://web:80 (the tunnel shares
# the stack's default network). Deploy with: h9g <host> stack up STACK
# (stack deploys a stack's override file with it). On a Proxmox host, --vmid ID
# works inside that container through `pct exec` (stacks in PVE_CT_STACKS_DIR).
# The stacks directory comes
# from <PREFIX>_STACKS_DIR for the host's setting, or --dir. Unattended runs
# need --stack and --yes (and --token when .env has none).

set -euo pipefail
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../.." && pwd)/lib}
# shellcheck source=../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../lib/docker.sh
source "$LIB/docker.sh"

# shellcheck disable=SC2034  # read by action_menu (lib/common.sh)
ACTIONS=(
  "status|A stack's tunnel (read-only)"
  "add|Add a Cloudflare Tunnel override to a stack"
  "remove|Move a stack's tunnel override aside"
)

MARK='# Written by h9g (docker/tunnel add)'
ACTION='' STACK='' DIR='' TOKEN='' TSERVICE=cloudflared IMAGE=cloudflare/cloudflared:latest REPLACE=0 LIST=0
AFTER=() words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --stack) need_value "$@"; shift; STACK=$1 ;;
    --dir) need_value "$@"; shift; DIR=$1 ;;
    --vmid) need_value "$@"; shift; DK_VMID=$1 ;;
    --token) need_arg "$@"; shift; TOKEN=$1 ;;
    --service) need_value "$@"; shift; TSERVICE=$1 ;;
    --image) need_value "$@"; shift; IMAGE=$1 ;;
    --after) need_arg "$@"; shift; [ -z "$1" ] || AFTER+=("$1") ;;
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
# The token is checked here, before any host is touched, and never echoed.
# (Length apart: macOS's regex engine refuses {n,m} bounds over 255.)
valid_token() { [ ${#1} -ge 32 ] && [ ${#1} -le 4096 ] && [[ $1 =~ ^[A-Za-z0-9+/=_-]+$ ]]; }
if [ -n "$TOKEN" ] && ! valid_token "$TOKEN"; then
  usage_error "--token takes one word of letters, digits and + / = _ - (a tunnel token, from the Cloudflare dashboard)"
fi
dk_stacks_dir

dk_target
dk_compose_require
if [ "$LIST" = 1 ]; then dk_stack_list_script "$DIR" | ssh_script; exit 0; fi
FILE='' WORK='' OVERRIDE=''

# ours FILE -> 0 when FILE on the host is an override this playbook wrote.
ours() { ssh_run "head -n 1 '$1' 2>/dev/null" | grep -qF "$MARK"; }

has_token() { ssh_run "grep -Eq '^[[:space:]]*(export[[:space:]]+)?TUNNEL_TOKEN[[:space:]]*=[[:space:]]*[^[:space:]]' '$WORK/.env' 2>/dev/null"; }

# put LOCAL REMOTE -> uploads LOCAL as REMOTE, readable only by its owner.
put() {
  dk_valid_path "$2" || die "not a safe path: $2"
  ssh_pipe "umask 077 && cat > '$2'" <"$1"
}

action_status() {
  local ov
  dk_need_stack
  ov=$(dk_override_name "$FILE")
  step "Tunnel of '$STACK' on ${DK_WHERE:-$SSH_DEST}"
  if [ -z "$OVERRIDE" ]; then
    info "no override file ($(basename "$ov")): no tunnel"
  elif ours "$OVERRIDE"; then
    ok "$(basename "$OVERRIDE") runs a tunnel (written by tunnel add)"
  else
    warn "$(basename "$OVERRIDE") exists but tunnel add didn't write it"
  fi
  if has_token; then ok "TUNNEL_TOKEN is set in $WORK/.env"; else info "no TUNNEL_TOKEN in $WORK/.env"; fi
  if [ -n "$OVERRIDE" ]; then
    info "Containers:"
    ssh_run "cd '$WORK' && docker compose -p '$STACK' $(dk_compose_files) ps -a" | sed 's/^/      /' || true
  fi
  result stack "$STACK"
}

action_add() {
  local ov name services svc s work rt envarg='' shown_after=''
  dk_need_stack
  require_cmd python3
  ov=$(dk_override_name "$FILE")
  name=$(basename "$ov")
  if [ -n "$OVERRIDE" ] && ! ours "$OVERRIDE" && [ "$REPLACE" = 0 ]; then
    die "$OVERRIDE exists and tunnel add didn't write it: pass --replace (it is kept as $name.homelab-bak)"
  fi
  services=$(ssh_run "cd '$WORK' && docker compose -p '$STACK' -f '$FILE' config --services" 2>/dev/null) \
    || die "docker compose can't read $FILE (try: h9g <host> stack plan $STACK)"
  svc=" $(printf '%s\n' "$services" | tr '\n' ' ')"
  case "$svc" in *" $TSERVICE "*) usage_error "--service: '$TSERVICE' is already a service of '$STACK'" ;; esac
  for s in ${AFTER[@]+"${AFTER[@]}"}; do
    case "$svc" in *" $s "*) ;; *) usage_error "--after: '$s' isn't a service of '$STACK' (it has:$svc)" ;; esac
  done
  if [ -z "$TOKEN" ] && ! has_token; then
    if is_interactive; then
      printf 'Tunnel token (Cloudflare dashboard > Networks > Tunnels; not shown): ' >&2
      IFS= read -rs TOKEN; printf '\n' >&2
      valid_token "$TOKEN" || usage_error "--token isn't a tunnel token"
    else
      usage_error "add needs --token: $WORK/.env has no TUNNEL_TOKEN"
    fi
  fi

  # The files, made locally; the token only ever in the .env copy (mode 600).
  work=$(mktemp -d "${TMPDIR:-/tmp}/homelab-tunnel.XXXXXX")
  chmod 700 "$work"
  local args=(tunnel --service "$TSERVICE" --image "$IMAGE")
  for s in ${AFTER[@]+"${AFTER[@]}"}; do args+=(--after "$s"); done
  if ! python3 "$LIB/compose.py" "${args[@]}" >"$work/override.yaml"; then rm -rf "$work"; exit 2; fi
  if [ -n "$TOKEN" ]; then
    ( umask 077; ssh_run "[ ! -f '$WORK/.env' ] || cat '$WORK/.env'" >"$work/.env" ) || { rm -rf "$work"; die "can't read $WORK/.env"; }
    if ! HOMELAB_ENV_VALUE=$TOKEN python3 "$LIB/compose.py" envset "$work/.env" TUNNEL_TOKEN; then rm -rf "$work"; exit 2; fi
  fi

  # Checked on the host, beside the stack (the check files are removed).
  rt="$WORK/.homelab-check"
  put "$work/override.yaml" "$rt.yaml"
  if [ -n "$TOKEN" ]; then put "$work/.env" "$rt.env"; envarg=" --env-file '$rt.env'"; fi
  if ! ssh_run "cd '$WORK' && docker compose -p '$STACK' -f '$FILE' -f '$rt.yaml'$envarg config --quiet"; then
    ssh_run "rm -f '$rt.yaml' '$rt.env'"; rm -rf "$work"
    die "docker compose rejected the stack with the tunnel (above): nothing was written"
  fi
  ssh_run "rm -f '$rt.yaml' '$rt.env'"

  [ ${#AFTER[@]} -eq 0 ] || shown_after=" after ${AFTER[*]}"
  step "Add a Cloudflare Tunnel ($TSERVICE$shown_after) to '$STACK' on ${DK_WHERE:-$SSH_DEST}"
  info "It will run:"
  [ -z "$OVERRIDE" ] || info "  cp -p '$ov' '$ov.homelab-bak'"
  info "  (write) $ov:"
  sed 's/^/        /' "$work/override.yaml"
  if [ -n "$TOKEN" ]; then
    info "  cd '$WORK' && { [ ! -f .env ] || cp -p .env .env.homelab-bak; }"
    info "  (write, mode 600) $WORK/.env: TUNNEL_TOKEN=•••••• (other lines unchanged)"
  else
    info "  ($WORK/.env keeps its TUNNEL_TOKEN)"
  fi
  if ! confirm "Write these on ${DK_WHERE:-$SSH_DEST}?"; then
    rm -rf "$work"; info "Nothing changed (unattended runs need --yes)."; exit 1
  fi
  if [ -n "$OVERRIDE" ]; then ssh_run "cp -p '$ov' '$ov.homelab-bak'" || { rm -rf "$work"; die "couldn't keep the old override: nothing changed"; }; fi
  if [ -n "$TOKEN" ]; then
    ssh_run "cd '$WORK' && { [ ! -f .env ] || cp -p .env .env.homelab-bak; }" || { rm -rf "$work"; die "couldn't keep the old .env: nothing changed"; }
    put "$work/.env" "$WORK/.env.homelab-new"
    ssh_run "cd '$WORK' && chmod 600 .env.homelab-new && mv .env.homelab-new .env"
  fi
  dk_upload "$work/override.yaml" "$ov"
  rm -rf "$work"
  ok "wrote $ov${TOKEN:+ and TUNNEL_TOKEN in $WORK/.env}"
  info "Next: in the Cloudflare dashboard give the tunnel a public hostname whose service is"
  info "one of:$(printf '%s\n' "$services" | sed 's|.*| http://&:<port>|' | tr -d '\n')"
  info "Deploy with: h9g <host> stack up $STACK${DK_VMID:+ --vmid $DK_VMID}"
  result stack "$STACK"
  result tunnel-service "$TSERVICE"
  result override-file "$ov"
}

action_remove() {
  dk_need_stack
  [ -n "$OVERRIDE" ] || { info "'$STACK' has no override file: nothing to remove."; return 0; }
  ours "$OVERRIDE" || die "$OVERRIDE wasn't written by tunnel add: change it with an editor instead"
  dk_change "Move the tunnel override of '$STACK' aside (TUNNEL_TOKEN stays in .env; nothing running changes until 'stack up')" \
    "mv '$OVERRIDE' '$OVERRIDE.homelab-bak'" \
    && ok "moved to $OVERRIDE.homelab-bak; deploy with: h9g <host> stack up $STACK${DK_VMID:+ --vmid $DK_VMID}"
  result stack "$STACK"
}

action_menu "$ACTION" status
