# shellcheck shell=bash
# shellcheck disable=SC2034  # DK_INSIDE is read by docker.sh, DK_PROJECT by services; EDIT_PY by lib/edit.sh
# What the docker pack's v3 playbooks share (docs/STANDARD.md §15): the
# core's lib/ (ssh, the protocol, the edit steps), this pack's Docker
# helpers (docker.sh), edit plans (dkedit.py) and compose files
# (compose.py), the connection, and the one way they change something. Sourced by each
# playbook's _lib.sh. playbook.json says what each action takes; h9g checks
# the inputs before any of this runs, and nothing here prompts.
LIB=${HOMELAB_LIB:?h9g sets HOMELAB_LIB}
# shellcheck source=/dev/null
source "$LIB/common.sh"
# shellcheck source=/dev/null
source "$LIB/h9g.sh"
# shellcheck source=/dev/null
source "$LIB/edit.sh"
DK_LIB=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)   # this pack's lib/
# shellcheck source=docker.sh
source "$DK_LIB/docker.sh"
EDIT_PY=$DK_LIB/dkedit.py

# dk3_connect -> SSH_DEST (the host h9g passes, TARGET_*). In a context h9g
# entered (a Proxmox container: H9G_CONTEXT, STANDARD.md §7.10) every remote
# command already goes inside it (H9G_INNER). Stops unless docker answers.
DK_INSIDE=${H9G_CONTEXT:-} DK_WHERE='' DK_PROJECT=''
# Inside a compose project (STANDARD.md §7.2.5: an entry with no connection of
# its own), the context ends in project/NAME: the project, and where Docker is
# is the part before it (a CT, or the host itself).
case "/$DK_INSIDE" in
  */project/*)
    if [ "$(basename "$(dirname "/$DK_INSIDE")")" = project ]; then
      DK_PROJECT=${DK_INSIDE##*/}
      DK_INSIDE=${DK_INSIDE%project/*}
      DK_INSIDE=${DK_INSIDE%/}
    fi ;;
esac
dk3_connect() {
  require_cmd ssh
  choose_ssh_target "Docker host" "" "${DOCKER_SSH_PORT:-22}" "${DOCKER_SSH_USER:-}"
  [ -z "$DK_INSIDE" ] || DK_WHERE="$DK_INSIDE on ${SSH_DEST}"
  dk_require
}

# dk3_where -> where it runs, for messages: "CT 105 on root@pve" or SSH_DEST.
# dk_log_opts SINCE TIMESTAMPS LINES: docker (compose) logs' options for a
# logs action's inputs (docs/STANDARD.md §7.1 in h9g): --since 5m/1h is
# docker's own duration, all (and --since at all) every line instead of the
# last LINES, --timestamps -t. SINCE was checked by its input's pattern.
dk_log_opts() {
  local out
  case "$1" in
    '') out="--tail $3" ;;
    all) out="" ;;
    *[mh]) out="--since $1" ;;
    *) die "--since: 5m, 1h or all, not '$1'" ;;
  esac
  if [ "$2" = 1 ]; then out="$out -t"; fi
  printf '%s' "${out# }"
}

dk3_where() { printf '%s' "${DK_WHERE:-$SSH_DEST}"; }

# dk3_rows -> a --list script's rows (kind word first) as ::h9g row lines.
dk3_rows() { awk -F'\t' -v OFS='\t' 'NF { $1 = "::h9g row"; print }'; }

# dk3_target WHAT -> the row's id (H9G_TARGET), checked as a Docker name.
dk3_target() {
  [ -n "${H9G_TARGET:-}" ] || h9g_refuse "which $1? run it on a row"
  dk_valid_name "$H9G_TARGET" || h9g_refuse "not a $1 name: $H9G_TARGET"
  printf '%s' "$H9G_TARGET"
}
