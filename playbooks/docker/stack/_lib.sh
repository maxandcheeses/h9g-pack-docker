# shellcheck shell=bash
# shellcheck disable=SC2034  # its variables are read by the actions
# What the stack actions share: lib/, the flags (each action takes those its
# @flags lists: flag_ok), the checks, and the target. Sourced by every action
# after it sets ACTION.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"

ACTION=${ACTION:-} STACK='' DIR='' WHICH=compose LINES=100 FOLLOW=0 LIST=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  flag_ok "$1" || usage_error "unknown argument: $1 (try --help)"
  case "$1" in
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
# A name typed without an action means status (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$STACK" ]; then STACK=$1; shift; ACTION=${ACTION:-status}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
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

