#!/usr/bin/env bash
# @name: Overview
# @description: Host and Docker engine: OS, uptime, memory, disks, engine version and counts
# @flags: [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 10
#
# Host and Docker engine: OS, uptime, memory, disks, engine version and
# counts. Read-only.

set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"
dbg_flags "" "$@"
connect
dbg_overview
step "Docker engine"
ssh_run "docker info --format 'Version:    {{.ServerVersion}} ({{.OperatingSystem}})
Storage:    {{.Driver}} in {{.DockerRootDir}}
Containers: {{.Containers}} ({{.ContainersRunning}} running, {{.ContainersPaused}} paused, {{.ContainersStopped}} stopped)
Images:     {{.Images}}'"
