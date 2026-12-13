#!/usr/bin/env bash
# @name: Docker images
# @description: List, inspect, pull, tag and remove Docker images; clean up unused ones
# @kind: actions
# @args: [list|inspect|pull|edit|rm|prune] [IMAGE]
# @flags: [--action ID] [--image REF] [--tag REF]... [--drop] [--values] [--all] [--list] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: inspect=image; pull=image:new; edit=image tag drop; rm=image; prune=all
# @values: edit
# @tags: docker, image, tag, pull, prune, cleanup
#
# h9g <host> images [list|inspect|pull|edit|rm|prune] [IMAGE]
#
#   list      images: id, size, age, containers using them (default, read-only)
#   inspect   one image: tags, digest, platform, ports, volumes, users (read-only)
#   pull      pull an image (e.g. nginx:1.27); running containers keep theirs
#   edit      its tags (images themselves can't change): --tag REF once per
#             tag it should have; new ones are added (docker tag), missing
#             ones removed (docker rmi of that tag only). Removing the last
#             tag deletes the image: refused while a container uses it, and
#             needs --drop otherwise. --values prints its tags
#   rm        remove an image no container uses
#   prune     remove dangling images (untagged leftovers); with --all, every
#             image no container uses. Lists them first, removes exactly those
#
# Changes show the exact docker command and ask y/n; --yes skips that and
# unattended runs need it. --list prints
# tab-separated rows for the live view: image ref id size created used-by.

set -euo pipefail
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../.." && pwd)/lib}
# shellcheck source=../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../lib/edit.sh
source "$LIB/edit.sh"

# shellcheck disable=SC2034  # read by action_menu (lib/common.sh)
ACTIONS=(
  "list|List images (read-only)"
  "inspect|Inspect an image (read-only)"
  "pull|Pull an image"
  "edit|Change an image's tags"
  "rm|Remove an image"
  "prune|Remove dangling (or with --all, unused) images"
)

ACTION='' IMAGE='' ALL=0 LIST=0 VALUES=0 DROP=0
words=()
# shellcheck disable=SC2034  # TARGET_* are read by choose_ssh_target
while [ $# -gt 0 ]; do
  case "$1" in
    --action) need_value "$@"; shift; ACTION=$1 ;;
    --image) need_value "$@"; shift; IMAGE=$1 ;;
    --all) ALL=1 ;;
    --tag) need_arg "$@"; edit_flag tag "$2"; shift ;;
    --values) VALUES=1 ;;
    --drop) DROP=1 ;;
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
# The first word is an action if it names one, else the image.
if [ $# -gt 0 ] && [ -z "$ACTION" ]; then
  case " $(action_ids)" in *" $1 "*) ACTION=$1; shift ;; esac
fi
# A name typed without an action means inspect (a --flag name keeps the menu).
if [ $# -gt 0 ] && [ -z "$IMAGE" ]; then IMAGE=$1; shift; ACTION=${ACTION:-inspect}; fi
[ $# -eq 0 ] || usage_error "unexpected '$1' (try --help)"
action_check "$ACTION"
[ -z "$IMAGE" ] || dk_valid_image "$IMAGE" || usage_error "not an image reference: $IMAGE"

dk_target
if [ "$LIST" = 1 ]; then dk_image_list_script | ssh_script; exit 0; fi

need_image() { [ -n "$IMAGE" ] || dk_pick IMAGE image "docker image ls --format '{{.Repository}}:{{.Tag}}' | grep -v '<none>'"; }

action_list() { dk_image_list_script | ssh_script | dk_table IMAGE ID SIZE CREATED USED-BY; }

action_inspect() {
  need_image
  ssh_run "docker image inspect -f 'Id:       {{.Id}}
Tags:     {{range .RepoTags}}{{.}} {{end}}
Digests:  {{range .RepoDigests}}{{.}} {{end}}
Created:  {{.Created}}
Platform: {{.Os}}/{{.Architecture}}
Size:     {{.Size}} bytes
Ports:    {{range \$p, \$v := index .Config \"ExposedPorts\"}}{{\$p}} {{end}}
Volumes:  {{range \$p, \$v := index .Config \"Volumes\"}}{{\$p}} {{end}}
Cmd:      {{json .Config.Cmd}}' '$IMAGE'"
  printf 'Used by:  %s\n' "$(dk_image_list_script | ssh_script | awk -F'\t' -v i="$IMAGE" '$2 == i || $3 == i { print ($6 == "" ? "-" : $6) }')"
}

action_pull() {
  [ -n "$IMAGE" ] || ask IMAGE "Image to pull (e.g. nginx:1.27)" ""
  dk_valid_image "$IMAGE" || usage_error "not an image reference: '$IMAGE' (try --help)"
  dk_change "Pull $IMAGE on ${SSH_DEST} (running containers keep their image until re-created)" \
    "docker pull '$IMAGE'" && ok "pulled $IMAGE"
}

action_edit() {
  need_image
  edit_dir
  ssh_run "docker image inspect '$IMAGE'" >"$EDIT_DIR/inspect.json" 2>/dev/null || die "no image '$IMAGE' on ${SSH_DEST}"
  ssh_run "id=\$(docker image inspect -f '{{.Id}}' '$IMAGE'); docker ps -a --format '{{.Names}} {{.Image}}' | while read -r n i; do [ \"\$(docker image inspect -f '{{.Id}}' \"\$i\" 2>/dev/null)\" = \"\$id\" ] && echo \"\$n\"; done; true" \
    >"$EDIT_DIR/users" || die "can't read the containers using $IMAGE"
  local a=(--inspect "$EDIT_DIR/inspect.json" --users "$EDIT_DIR/users")
  if [ "$VALUES" = 1 ]; then edit_values image "${a[@]}"; return 0; fi
  edit_has_fields || edit_ask image "${a[@]}"
  edit_has_fields || { info "Nothing changed."; return 0; }
  [ "$DROP" = 0 ] || a+=(--drop)
  edit_apply image "Edit image $IMAGE on ${SSH_DEST}" "${a[@]}"
}

action_rm() {
  local u
  need_image
  u=$(dk_image_list_script | ssh_script | awk -F'\t' -v i="$IMAGE" '$2 == i || $3 == i { print $6 }')
  [ -z "$u" ] || die "$IMAGE is used by: $u (remove those containers first)"
  dk_change "Remove image $IMAGE on ${SSH_DEST}" "docker image rm '$IMAGE'" && ok "removed $IMAGE"
}

action_prune() {
  local rows refs cmd=docker\ image\ rm what=dangling
  rows=$(dk_image_list_script | ssh_script)
  if [ "$ALL" = 1 ]; then
    what=unused
    refs=$(printf '%s\n' "$rows" | awk -F'\t' '$6 == "" { print ($2 ~ /<none>/ ? $3 : $2) }')
  else
    refs=$(printf '%s\n' "$rows" | awk -F'\t' '$6 == "" && $2 ~ /<none>/ { print $3 }')
  fi
  if [ -z "$refs" ]; then ok "no $what images: nothing to remove"; return 0; fi
  info "These $what images:"
  printf '%s\n' "$refs" | sed 's/^/      /'
  for r in $refs; do dk_valid_image "$r" && cmd+=" '$r'"; done
  dk_change "Remove $(printf '%s\n' "$refs" | wc -l | tr -d ' ') $what image(s) on ${SSH_DEST}" "$cmd" && ok "removed"
}

action_menu "$ACTION" list
