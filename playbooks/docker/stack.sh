#!/usr/bin/env bash
# @name: Compose stacks
# @description: List, plan, deploy, edit and roll back Docker Compose stacks
# @kind: stack
# @guests: ct
# @args: [list|status|plan|pull|up|down|restart|logs|edit|new|rollback] [STACK]
# @flags: [--action ID] [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: status=stack; plan=stack; pull=stack; up=stack; down=stack; restart=stack; logs=stack lines follow; edit=stack file; new=stack:new; rollback=stack
# @terminal: edit, new
# @tags: docker, compose, stack, deploy, rollback, edit
#
# h9g <host> stack [list|status|plan|pull|up|down|restart|logs|edit|new|rollback] [STACK]
#
#   list      stacks: compose projects Docker knows, plus compose files in
#             <PREFIX>_STACKS_DIR (or --dir) that aren't up yet (default, read-only)
#   status    a stack's containers (read-only)
#   plan      checks the compose file and shows what `up` would change (read-only)
#   pull      pulls its images; nothing running changes
#   up        shows the plan, asks, then deploys (docker compose up -d). The
#             files it deployed are kept, so `rollback` can go back to them.
#             A stack's override file (docker-compose.override.yaml beside
#             docker-compose.yaml; `tunnel` writes one) is deployed with it
#   down      stops and removes its containers (volumes are kept)
#   restart   restarts its containers
#   logs      its log (--lines N, --follow)
#   edit      opens its compose file (or with --file env, its .env) in
#             $EDITOR here, checks it on the host, shows the diff and asks
#             before saving; then offers `up`
#   new       a new stack <STACKS_DIR>/<NAME>/compose.yaml, written the same way
#   rollback  restores the files deployed before the last `up` and deploys them
#             (images named by tag get whatever the tag points to now; pin
#             digests for exact rollbacks)
#
# On a Proxmox host, --vmid ID works inside that container (running, with
# Docker: proxmox/ct-docker install) through `pct exec`; its stacks live in
# <PREFIX>_CT_STACKS_DIR or PVE_CT_STACKS_DIR (default /opt/stacks).
# The stacks directory comes from <PREFIX>_STACKS_DIR for the host's setting
# (UNRAID_HOST -> UNRAID_STACKS_DIR), or --dir; it is never guessed. Changes
# show the exact commands and ask y/n; --yes skips that and unattended runs
# need it. edit and new need a terminal. --list
# prints tab-separated rows for the live view: stack name status services running file.

set -euo pipefail
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../.." && pwd)/lib}
# shellcheck source=../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../lib/docker.sh
source "$LIB/docker.sh"

# shellcheck disable=SC2034  # read by action_menu (lib/common.sh)
ACTIONS=(
  "list|List stacks (read-only)"
  "status|A stack's containers (read-only)"
  "plan|What 'up' would change (read-only)"
  "pull|Pull a stack's images"
  "up|Deploy a stack (docker compose up -d)"
  "down|Stop and remove a stack's containers"
  "restart|Restart a stack's containers"
  "logs|A stack's log"
  "edit|Edit a stack's compose file or .env"
  "new|Create a new stack"
  "rollback|Go back to the files deployed before the last up"
)

ACTION='' STACK='' DIR='' WHICH=compose LINES=100 FOLLOW=0 LIST=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --stack) need_value "$@"; shift; STACK=$1 ;;
    --dir) need_value "$@"; shift; DIR=$1 ;;
    --vmid) need_value "$@"; shift; DK_VMID=$1 ;;
    --file) need_value "$@"; shift; WHICH=$1 ;;
    --lines) need_value "$@"; shift; LINES=$1 ;;
    --follow|-f) FOLLOW=1 ;;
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
# The first word is an action if it names one, else the stack.
if [ $# -gt 0 ] && [ -z "$ACTION" ]; then
  case " $(action_ids)" in *" $1 "*) ACTION=$1; shift ;; esac
fi
# A name typed without an action means status (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$STACK" ]; then STACK=$1; shift; ACTION=${ACTION:-status}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
action_check "$ACTION"
[ -z "$STACK" ] || dk_valid_name "$STACK" || usage_error "not a stack name: $STACK"
case "$LINES" in ''|*[!0-9]*) usage_error "--lines must be a number: $LINES" ;; esac
case "$WHICH" in compose|env) ;; *) usage_error "--file must be compose or env: $WHICH" ;; esac
dk_stacks_dir

dk_target
dk_compose_require
if [ "$LIST" = 1 ]; then dk_stack_list_script "$DIR" | ssh_script; exit 0; fi

FILE='' WORK='' OVERRIDE=''
rows() { dk_stack_list_script "$DIR" | ssh_script; }
need_stack() { dk_need_stack; }

# compose ARGS -> the command line for this stack, run from its directory (so
# .env applies), with its override file when it has one (STANDARD.md §7.2.2).
compose() { printf "cd '%s' && docker compose -p '%s' %s %s" "$WORK" "$STACK" "$(dk_compose_files)" "$*"; }

action_list() { rows | dk_table STACK STATUS SERVICES RUNNING FILE; }

action_status() { need_stack; ssh_run "$(compose ps -a)"; }

action_plan() {
  need_stack
  step "Plan for '$STACK' ($FILE${OVERRIDE:+ + $(basename "$OVERRIDE")})"
  ssh_run "$(compose config --quiet)" || die "the compose file has errors (above): nothing would deploy"
  ok "compose file is valid"
  info "Images:"; ssh_run "$(compose config --images)" | sed 's/^/      /'
  info "What 'up' would do:"
  if ! ssh_run "$(compose up --dry-run -d) 2>&1" | sed 's/^/      /'; then
    warn "this docker compose can't dry-run; current containers:"
    ssh_run "$(compose ps -a)"
  fi
}

action_pull() {
  need_stack
  step "Pulling images for '$STACK' (nothing running changes)"
  ssh_run "$(compose pull)"
}

action_up() {
  need_stack
  action_plan
  # After a successful up the deployed files become .homelab/deployed; the
  # ones before move to .homelab/previous (what rollback restores).
  local keep files
  files="'$(basename "$FILE")'"
  [ -z "$OVERRIDE" ] || files="$files '$(basename "$OVERRIDE")'"
  keep="mkdir -p .homelab && rm -rf .homelab/previous && { [ ! -d .homelab/deployed ] || mv .homelab/deployed .homelab/previous; } && mkdir .homelab/deployed && cp $files .homelab/deployed/ && { [ ! -f .env ] || cp -p .env .homelab/deployed/; }"
  dk_change "Deploy '$STACK' on ${DK_WHERE:-$SSH_DEST}" "$(compose up -d --remove-orphans) && $keep" && ok "'$STACK' is up"
}

action_down()    { need_stack; dk_change "Stop and remove '$STACK' (volumes are kept)" "$(compose down)" && ok "'$STACK' is down"; }
action_restart() { need_stack; dk_change "Restart '$STACK'" "$(compose restart)" && ok "'$STACK' restarted"; }

action_logs() {
  need_stack
  if [ "$FOLLOW" = 1 ]; then
    info "Following; Ctrl-C to stop."
    on_interrupt_return ssh_run "$(compose logs --tail 20 -f)" || true
  else
    ssh_run "$(compose logs --tail "$LINES")"
  fi
}

# write_compose REMOTE_FILE START -> edit START (a local file) in $EDITOR until
# docker compose accepts it on the host, show the diff, ask, then save it.
write_compose() {
  local remote=$1 start=$2 work tmp dir check
  [ -t 0 ] && [ -t 1 ] || usage_error "$ACTION opens an editor: it needs a terminal"
  work=$(mktemp -d "${TMPDIR:-/tmp}/homelab-stack.XXXXXX")
  tmp="$work/compose.yaml"
  cp "$start" "$tmp"
  dir=$(dirname "$remote")
  check="$dir/.homelab-check.yaml"
  local ed=${VISUAL:-${EDITOR:-vi}}
  command -v "${ed%% *}" >/dev/null 2>&1 || { warn "editor '$ed' isn't available here: using vi"; ed='vi'; }
  while :; do
    # shellcheck disable=SC2086  # "code -w" is a command and its flag
    $ed "$tmp"
    if cmp -s "$start" "$tmp"; then info "No changes: nothing saved."; rm -rf "$work"; return 1; fi
    ssh_run "mkdir -p '$dir'"
    dk_upload "$tmp" "$check"
    if ssh_run "cd '$dir' && docker compose -f '$check' config --quiet"; then
      ssh_run "rm -f '$check'"
      break
    fi
    ssh_run "rm -f '$check'"
    warn "docker compose rejected it (above)"
    confirm "Edit it again?" || { info "Nothing saved."; rm -rf "$work"; return 1; }
  done
  step "Changes to $remote"
  diff -u "$start" "$tmp" | sed '1,2d' || true
  if ! confirm "Save it on ${DK_WHERE:-$SSH_DEST}?"; then info "Nothing saved."; rm -rf "$work"; return 1; fi
  ssh_run "[ ! -f '$remote' ] || cp '$remote' '$remote.homelab-bak'"
  dk_upload "$tmp" "$remote"
  rm -rf "$work"
  ok "saved $remote (the old one is $remote.homelab-bak)"
}

# write_env -> edit the stack's .env in $EDITOR until docker compose accepts
# the stack with it, show the diff, ask, then save it (the old one kept as
# .env.homelab-bak).
write_env() {
  local work env="$WORK/.env" check="$WORK/.homelab-check.env" ed
  [ -t 0 ] && [ -t 1 ] || usage_error "edit opens an editor: it needs a terminal"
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
    warn "docker compose rejected the stack with it (above)"
    confirm "Edit it again?" || { info "Nothing saved."; rm -rf "$work"; return 1; }
  done
  step "Changes to $env"
  diff -u "$work/orig" "$work/.env" | sed '1,2d' || true
  if ! confirm "Save it on ${DK_WHERE:-$SSH_DEST}?"; then info "Nothing saved."; rm -rf "$work"; return 1; fi
  ssh_run "[ ! -f '$env' ] || cp -p '$env' '$env.homelab-bak'"
  dk_upload "$work/.env" "$env"
  rm -rf "$work"
  ok "saved $env (the old one is $env.homelab-bak)"
}

action_edit() {
  local local_copy
  need_stack
  if [ "$WHICH" = env ]; then
    if write_env && confirm "Deploy with it now (plan, then up)?"; then action_up; fi
    return 0
  fi
  local_copy=$(mktemp "${TMPDIR:-/tmp}/homelab-orig.XXXXXX")
  ssh_run "cat '$FILE'" >"$local_copy"
  if write_compose "$FILE" "$local_copy"; then
    rm -f "$local_copy"
    if confirm "Deploy the new version now (plan, then up)?"; then action_up; fi
  else
    rm -f "$local_copy"
  fi
}

action_new() {
  local tmpl
  dk_need_dir
  [ -n "$STACK" ] || ask STACK "New stack name (letters, digits, - _ .)" ""
  dk_valid_name "$STACK" || usage_error "not a stack name: '$STACK'"
  FILE="$DIR/$STACK/compose.yaml" WORK="$DIR/$STACK"
  ! ssh_run "[ -e '$WORK' ]" || die "$WORK already exists: edit that stack instead"
  tmpl=$(mktemp "${TMPDIR:-/tmp}/homelab-new.XXXXXX")
  cat >"$tmpl" <<'YAML'
# A new stack: describe its services, save and quit. h9g checks it
# with `docker compose config` on the host before anything is written.
services:
  app:
    image: nginx:alpine
    restart: unless-stopped
    ports:
      - "8080:80"
YAML
  if write_compose "$FILE" "$tmpl"; then
    rm -f "$tmpl"
    if confirm "Deploy it now (plan, then up)?"; then action_up; fi
  else
    rm -f "$tmpl"
  fi
}

action_rollback() {
  need_stack
  local base ov
  base=$(basename "$FILE")
  ov=$(basename "$(dk_override_name "$FILE")")
  ssh_run "[ -f '$WORK/.homelab/previous/$base' ]" \
    || die "nothing to roll back to: '$STACK' has no files from before its last up (rollback needs two ups through h9g)"
  step "Rollback of '$STACK': the compose file goes back to"
  ssh_run "diff -u '$FILE' '$WORK/.homelab/previous/$base'" | sed '1,2d' || true
  dk_change "Restore the previous files of '$STACK' and deploy them" \
    "cd '$WORK' && cp '.homelab/previous/$base' '$base' && { if [ -f '.homelab/previous/$ov' ]; then cp '.homelab/previous/$ov' '$ov'; elif [ -f '$ov' ]; then mv '$ov' '$ov.homelab-bak'; fi; } && { [ ! -f .homelab/previous/.env ] || cp -p .homelab/previous/.env .env; } && set -- -f '$base' && { [ ! -f '$ov' ] || set -- \"\$@\" -f '$ov'; } && docker compose -p '$STACK' \"\$@\" up -d --remove-orphans && rm -rf .homelab/deployed && mv .homelab/previous .homelab/deployed" \
    && ok "'$STACK' is back on its previous files"
}

action_menu "$ACTION" list
