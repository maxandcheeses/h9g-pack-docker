# shellcheck shell=bash
# shellcheck disable=SC2034  # FILE, WORK, OVERRIDE... are read by the actions
# What the stack actions share: the pack's lib/dk.sh, the connection, the
# stacks folder (lib/docker.sh's dk_stacks_dir, in this pack: from the host's settings,
# never guessed), the row's stack, and compose command lines.
# shellcheck source=../../lib/dk.sh
source "$(dirname "$0")/../../lib/dk.sh"
dk3_connect
dk_compose_require
DIR='' STACK='' FILE='' WORK='' OVERRIDE=''
dk_stacks_dir

# need_stack -> STACK (the row's), FILE, WORK and OVERRIDE (dk_need_stack).
need_stack() {
  STACK=$(dk3_target project)
  dk_need_stack
}

# compose ARGS -> the command line for this stack, run from its folder (so
# .env applies), with its override file when it has one.
compose() { printf "cd '%s' && docker compose -p '%s' %s %s" "$WORK" "$STACK" "$(dk_compose_files)" "$*"; }

# show_plan -> checks the compose file and shows what up would do (log lines).
show_plan() {
  echo "Plan for '$STACK' ($FILE${OVERRIDE:+ + $(basename "$OVERRIDE")})"
  ssh_run "$(compose config --quiet)" || h9g_refuse "the compose file has errors (above): nothing would deploy"
  echo "The compose file is valid. Images:"
  ssh_run "$(compose config --images)" | sed 's/^/  /'
  echo "What up would do:"
  if ! ssh_run "$(compose up --dry-run -d) 2>&1" | sed 's/^/  /'; then
    echo "(this docker compose can't dry-run; its containers now:)"
    ssh_run "$(compose ps -a)"
  fi
}

# up_cmd -> the deploy: up, then the deployed files become .homelab/deployed
# and the ones before .homelab/previous (what rollback restores).
up_cmd() {
  local keep files
  files="'$(basename "$FILE")'"
  [ -z "$OVERRIDE" ] || files="$files '$(basename "$OVERRIDE")'"
  keep="mkdir -p .homelab && rm -rf .homelab/previous && { [ ! -d .homelab/deployed ] || mv .homelab/deployed .homelab/previous; } && mkdir .homelab/deployed && cp $files .homelab/deployed/ && { [ ! -f .env ] || cp -p .env .homelab/deployed/; }"
  printf '%s && %s' "$(compose up -d --remove-orphans)" "$keep"
}

# write_env -> edit the stack's .env in $EDITOR until docker compose accepts
# the stack with it, show the diff, ask, then save it (the old one kept as
# .env.homelab-bak). 1 when nothing was saved. Needs a terminal (edit is
# "terminal": true).
write_env() {
  local work env="$WORK/.env" check="$WORK/.homelab-check.env" ed
  work=$(mktemp -d "${TMPDIR:-/tmp}/homelab-env.XXXXXX")
  ssh_run "[ ! -f '$env' ] || cat '$env'" >"$work/orig"
  cp "$work/orig" "$work/.env"
  ed=${VISUAL:-${EDITOR:-vi}}
  command -v "${ed%% *}" >/dev/null 2>&1 || { warn "editor '$ed' isn't available here: using vi"; ed='vi'; }
  while :; do
    # shellcheck disable=SC2086  # "code -w" is a command and its flag
    $ed "$work/.env"
    if cmp -s "$work/orig" "$work/.env"; then info "No changes: nothing saved."; rm -rf "$work"; return 1; fi
    dk_upload "$work/.env" "$check"
    if ssh_run "$(compose --env-file "'$check'" config --quiet)"; then ssh_run "rm -f '$check'"; break; fi
    ssh_run "rm -f '$check'"
    warn "docker compose rejected the project with it (above)"
    confirm "Edit it again?" || { info "Nothing saved."; rm -rf "$work"; return 1; }
  done
  step "Changes to $env"
  diff -u "$work/orig" "$work/.env" | sed '1,2d' || true
  if ! confirm "Save it on $(dk3_where)?"; then info "Nothing saved."; rm -rf "$work"; return 1; fi
  ssh_run "[ ! -f '$env' ] || cp -p '$env' '$env.homelab-bak'"
  dk_upload "$work/.env" "$env"
  rm -rf "$work"
  ok "saved $env (the old one is $env.homelab-bak)"
}

# ------------------------------------------------------------------ tunnels
# The first line of an override tunnel-add wrote (the old group's words, so
# overrides written before still count as ours).
MARK='# Written by h9g (docker/tunnel add)'

# ours FILE -> 0 when FILE on the host is an override tunnel-add wrote.
ours() { ssh_run "head -n 1 '$1' 2>/dev/null" | grep -qF "$MARK"; }

has_token() { ssh_run "grep -Eq '^[[:space:]]*(export[[:space:]]+)?TUNNEL_TOKEN[[:space:]]*=[[:space:]]*[^[:space:]]' '$WORK/.env' 2>/dev/null"; }

# put LOCAL REMOTE -> uploads LOCAL as REMOTE, readable only by its owner.
put() {
  dk_valid_path "$2" || die "not a safe path: $2"
  ssh_pipe "umask 077 && cat > '$2'" <"$1"
}
