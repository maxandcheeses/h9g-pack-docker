#!/usr/bin/env bash
# @name: Add a Cloudflare Tunnel override to a stack
# @description: Add a Cloudflare Tunnel override to a stack
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--token TOKEN] [--service NAME] [--image REF] [--after SERVICE]... [--replace] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack token service image after replace
# @guests: ct
# @results: stack, tunnel-service, override-file
# @secrets: token
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 20
#
# h9g <host> tunnel add [STACK]
#
# Writes the override file Compose pairs with the stack's compose
# file (docker-compose.yaml -> docker-compose.override.yaml) with
# one service running `cloudflared tunnel run`:
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='add'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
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
run
