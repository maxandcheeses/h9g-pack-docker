#!/usr/bin/env bash
# @name: Deploy a stack (docker compose up -d)
# @description: Deploy a stack (docker compose up -d)
# @args: [STACK]
# @flags: [--stack NAME] [--dir PATH] [--vmid ID] [--file compose|env] [--lines N] [--follow] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: stack
# @guests: ct
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER DOCKER_STACKS_DIR PVE_CT_STACKS_DIR UNRAID_STACKS_DIR
# @mounts: ssh
# @order: 50
#
# h9g <host> stack up [STACK]
#
# Shows the plan, asks, then deploys (docker compose up -d). The
# files it deployed are kept, so `rollback` can go back to them.
# A stack's override file (docker-compose.override.yaml beside
# docker-compose.yaml; `tunnel` writes one) is deployed with it
#
# It shows the exact commands and asks first; --yes skips that (unattended runs need it).

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='up'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  action_up
}
run
