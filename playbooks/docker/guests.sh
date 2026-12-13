#!/usr/bin/env bash
# @name: Docker containers
# @description: Start, stop, restart or stop-start a container on a Docker host
# @kind: guests
# @hidden: true
# @flags: [--list] [--kind docker] [--guest NAME] [--action start|stop|restart|stop-start|force-stop|force-restart|describe|logs|shell|list|edit|rollback|raw] [--lines N] [--follow] [--timeout S] [--force] [--name NEW] [--image REF] [--command CMD] [--entrypoint CMD] [--restart no|always|unless-stopped|on-failure] [--cpus N] [--memory SIZE] [--publish SPEC]... [--env KEY=VALUE]... [--mount SRC:DST]... [--net NAME:IP]... [--label KEY=VALUE]... [--hostname NAME] [--run-as USER] [--device PATH]... [--cap-add CAP]... [--cap-drop CAP]... [--privileged yes|no] [--log-driver NAME] [--log-opt KEY=VALUE]... [--health-cmd CMD] [--drop] [--values] [--host HOST [--port N] [--user U] | --ssh-alias NAME] [--yes]
# @asks: edit=name:new image command entrypoint restart cpus memory publish env mount net label hostname run-as device cap-add cap-drop privileged log-driver log-opt health-cmd drop
# @values: edit
# @terminal: raw
# @tags: docker, container, start, stop, restart, power
#
# Changes guest state, so it always asks before acting. It asks which Docker
# host (a host from a list, or an ssh config alias), which container (with
# its status), and which action; only the actions that fit its status are
# offered.
#
# Actions:
#   start        start a stopped container
#   stop         graceful stop (docker stop), up to --timeout s
#   restart      docker restart
#   stop-start   graceful stop, then start
#   force-stop   docker kill; last resort
#   force-restart  force-stop, then start
#   describe     image, networks and IPs, ports, mounts (read-only)
#   logs         a container's log (--lines N, --follow); read-only
#   shell        a shell in a container (docker exec -it, bash or sh)
#   list         the containers (read-only)
#   edit         change its settings, starting from what they are now
#                (STANDARD.md §7.8; containers: see `container --help`)
#   rollback     a container: back to the one its last edit kept
#   raw          a compose container's file in $EDITOR
#                (checked, diffed and confirmed); needs a terminal
#
# Hidden from help and the live view's p: the guest verbs (`h9g <host> web reboot`) and
# The live view run it.
#
# --list prints every guest as tab-separated fields (read-only, for
# `h9g <host> guests`): kind id status name host cpu% mem maxmem uptime
# info addresses, after a "#host<TAB>hostname" line. The body is shared with
# unraid/guests.sh: lib/dockerguests.sh.
#
# Unattended runs need --guest, --action and --yes; a timed-out stop only
# turns into a force-stop with --force.

set -euo pipefail
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../.." && pwd)/lib}
# shellcheck source=../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../lib/edit.sh
source "$LIB/edit.sh"

# shellcheck disable=SC2034  # read by lib/dockerguests.sh
DG_WHERE="Docker host" DG_HOST='' DG_PORT=${DOCKER_SSH_PORT:-22} DG_USER=${DOCKER_SSH_USER:-}
# shellcheck disable=SC2034
DG_TIMEOUT=${DOCKER_STOP_TIMEOUT:-120} DG_KINDS="docker"
# homelab-lint: allow no-help (lib/dockerguests.sh parses -h/--help: show_help "$0")
# shellcheck source=../../lib/dockerguests.sh
source "$LIB/dockerguests.sh"

