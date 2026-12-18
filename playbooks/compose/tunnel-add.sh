#!/usr/bin/env bash
# shellcheck disable=SC2153  # WORK comes from _lib.sh (need_stack)
# compose tunnel-add (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
require_cmd python3
need_stack
TOKEN=${H9G_IN_TOKEN:-} TSERVICE=${H9G_IN_SERVICE:-cloudflared} IMAGE=${H9G_IN_IMAGE:-cloudflare/cloudflared:latest}
unset H9G_IN_TOKEN
# The token is checked before it goes anywhere, and never echoed. (Length
# apart: macOS's regex engine refuses {n,m} bounds over 255.)
if [ -n "$TOKEN" ] && ! { [ ${#TOKEN} -ge 32 ] && [ ${#TOKEN} -le 4096 ] && [[ $TOKEN =~ ^[A-Za-z0-9+/=_-]+$ ]]; }; then
  h9g_refuse "--token takes one word of letters, digits and + / = _ - (a tunnel token, from the Cloudflare dashboard)"
fi
AFTER=()
while IFS= read -r s; do [ -z "$s" ] || AFTER+=("$s"); done <<<"${H9G_IN_AFTER:-}"
ov=$(dk_override_name "$FILE")
name=$(basename "$ov")
if [ -n "$OVERRIDE" ] && ! ours "$OVERRIDE" && [ "${H9G_IN_REPLACE:-0}" != 1 ]; then
  h9g_refuse "$OVERRIDE exists and tunnel-add didn't write it: pass --replace (it is kept as $name.homelab-bak)"
fi
services=$(ssh_run "cd '$WORK' && docker compose -p '$STACK' -f '$FILE' config --services" 2>/dev/null) \
  || h9g_refuse "docker compose can't read $FILE (try plan, p)"
svc=" $(printf '%s\n' "$services" | tr '\n' ' ')"
case "$svc" in *" $TSERVICE "*) h9g_refuse "--service: '$TSERVICE' is already a service of '$STACK'" ;; esac
for s in ${AFTER[@]+"${AFTER[@]}"}; do
  case "$svc" in *" $s "*) ;; *) h9g_refuse "--after: '$s' isn't a service of '$STACK' (it has:$svc)" ;; esac
done
[ -n "$TOKEN" ] || has_token || h9g_refuse "--token is needed: $WORK/.env has no TUNNEL_TOKEN"

# The files, made locally; the token only ever in the .env copy (mode 600).
work=$(mktemp -d "${TMPDIR:-/tmp}/homelab-tunnel.XXXXXX")
chmod 700 "$work"
trap 'rm -rf "$work"' EXIT
args=(tunnel --service "$TSERVICE" --image "$IMAGE")
for s in ${AFTER[@]+"${AFTER[@]}"}; do args+=(--after "$s"); done
python3 "$DK_LIB/compose.py" "${args[@]}" >"$work/override.yaml" || exit 2
if [ -n "$TOKEN" ]; then
  ( umask 077; ssh_run "[ ! -f '$WORK/.env' ] || cat '$WORK/.env'" >"$work/.env" ) || die "can't read $WORK/.env"
  HOMELAB_ENV_VALUE=$TOKEN python3 "$DK_LIB/compose.py" envset "$work/.env" TUNNEL_TOKEN || exit 2
fi

# Checked on the host, beside the stack (the check files are removed).
rt="$WORK/.homelab-check" envarg=''
put "$work/override.yaml" "$rt.yaml"
if [ -n "$TOKEN" ]; then put "$work/.env" "$rt.env"; envarg=" --env-file '$rt.env'"; fi
if ! ssh_run "cd '$WORK' && docker compose -p '$STACK' -f '$FILE' -f '$rt.yaml'$envarg config --quiet"; then
  ssh_run "rm -f '$rt.yaml' '$rt.env'"
  h9g_refuse "docker compose rejected the project with the tunnel (above): nothing was written"
fi
ssh_run "rm -f '$rt.yaml' '$rt.env'"

if h9g_planning; then
  echo "Add a Cloudflare Tunnel ($TSERVICE${AFTER[*]+ after ${AFTER[*]}}) to '$STACK' on $(dk3_where):"
  sed 's/^/  /' "$work/override.yaml"
  [ -z "$OVERRIDE" ] || h9g_plan "cp -p '$ov' '$ov.homelab-bak'"
  h9g_plan "(write) $ov"
  if [ -n "$TOKEN" ]; then
    h9g_plan "cd '$WORK' && { [ ! -f .env ] || cp -p .env .env.homelab-bak; }"
    h9g_plan "(write, mode 600) $WORK/.env: TUNNEL_TOKEN=•••••• (other lines unchanged)"
  else
    echo "$WORK/.env keeps its TUNNEL_TOKEN."
  fi
  exit 0
fi
if [ -n "$OVERRIDE" ]; then ssh_run "cp -p '$ov' '$ov.homelab-bak'" || die "couldn't keep the old override: nothing changed"; fi
if [ -n "$TOKEN" ]; then
  ssh_run "cd '$WORK' && { [ ! -f .env ] || cp -p .env .env.homelab-bak; }" || die "couldn't keep the old .env: nothing changed"
  put "$work/.env" "$WORK/.env.homelab-new"
  ssh_run "cd '$WORK' && chmod 600 .env.homelab-new && mv .env.homelab-new .env"
fi
dk_upload "$work/override.yaml" "$ov"
ok "wrote $ov${TOKEN:+ and TUNNEL_TOKEN in $WORK/.env}"
info "Next: in the Cloudflare dashboard give the tunnel a public hostname whose service is"
info "one of:$(printf '%s\n' "$services" | sed 's|.*| http://&:<port>|' | tr -d '\n')"
info "deploy it with up (U on the compose view)"
h9g_result project "$STACK"
h9g_result tunnel-service "$TSERVICE"
h9g_result override-file "$ov"
