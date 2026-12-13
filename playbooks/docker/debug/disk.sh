#!/usr/bin/env bash
# @name: Disk use
# @description: What images, containers, volumes and build cache take up
# @flags: [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 90
#
# What images, containers, volumes and build cache take up. Read-only.

set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dbg_flags "" "$@"
connect
step "Docker disk use"
ssh_run "docker system df"
