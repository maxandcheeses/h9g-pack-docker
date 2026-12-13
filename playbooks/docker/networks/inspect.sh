#!/usr/bin/env bash
# @name: Inspect a network and its containers' addresses
# @description: Inspect a network and its containers' addresses (read-only)
# @args: [NETWORK] [CONTAINER]
# @flags: [--network NAME] [--container NAME] [--driver bridge|macvlan|ipvlan] [--subnet CIDR] [--gateway IP] [--parent IFACE] [--name NEW] [--ip-range CIDR] [--internal yes|no] [--attachable yes|no] [--label KEY=VALUE]... [--opt KEY=VALUE]... [--drop] [--ip IP] [--host HOST [--port N] [--user U] | --ssh-alias NAME]
# @asks: network
# @settings: DOCKER_SSH_PORT DOCKER_SSH_USER
# @mounts: ssh
# @order: 20
#
# h9g <host> networks inspect [NETWORK] [CONTAINER]
#
# One network and every container's address on it (read-only)

# shellcheck disable=SC2153  # _lib.sh sets the globals
set -euo pipefail
# shellcheck disable=SC2034  # read by _lib.sh
ACTION='inspect'
# shellcheck source=/dev/null
source "$(dirname "$0")/_lib.sh"

run() {
  need_network
  ssh_run "docker network inspect -f 'Name:     {{.Name}} ({{.Id}})
Driver:   {{.Driver}}, scope {{.Scope}}{{if .Internal}}, internal{{end}}{{if .Attachable}}, attachable{{end}}
Subnets:{{range .IPAM.Config}}
  {{index . \"Subnet\"}}{{with index . \"Gateway\"}} via {{.}}{{end}}{{with index . \"IPRange\"}} (range {{.}}){{end}}{{end}}
Options:{{range \$k, \$v := .Options}}
  {{\$k}}={{\$v}}{{end}}
Containers:{{range .Containers}}
  {{.Name}}  {{.IPv4Address}}{{if .MacAddress}}  mac {{.MacAddress}}{{end}}{{end}}' '$NETWORK'"
}
run
