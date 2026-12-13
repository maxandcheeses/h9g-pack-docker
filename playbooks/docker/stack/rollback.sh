#!/usr/bin/env bash
# @name: Go back to the files deployed before the last up
# @description: Go back to the files deployed before the last up
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 110
#
# h9g <host> stack rollback [STACK]
#
# Restores the files deployed before the last `up` and deploys them
# (images named by tag get whatever the tag points to now; pin
# digests for exact rollbacks)
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='rollback'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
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
run
