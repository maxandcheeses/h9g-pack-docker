#!/usr/bin/env bash
# debug overview (playbook.json says what it is and takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
dbg_overview
step "Docker engine"
ssh_run "docker info --format 'Version:    {{.ServerVersion}} ({{.OperatingSystem}})
Storage:    {{.Driver}} in {{.DockerRootDir}}
Containers: {{.Containers}} ({{.ContainersRunning}} running, {{.ContainersPaused}} paused, {{.ContainersStopped}} stopped)
Images:     {{.Images}}'"
