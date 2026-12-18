#!/usr/bin/env bash
# networks inspect (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
net=$(dk3_target network)
ssh_run "docker network inspect -f 'Name:     {{.Name}} ({{.Id}})
Driver:   {{.Driver}}, scope {{.Scope}}{{if .Internal}}, internal{{end}}{{if .Attachable}}, attachable{{end}}
Subnets:{{range .IPAM.Config}}
  {{index . \"Subnet\"}}{{with index . \"Gateway\"}} via {{.}}{{end}}{{with index . \"IPRange\"}} (range {{.}}){{end}}{{end}}
Options:{{range \$k, \$v := .Options}}
  {{\$k}}={{\$v}}{{end}}
Containers:{{range .Containers}}
  {{.Name}}  {{.IPv4Address}}{{if .MacAddress}}  mac {{.MacAddress}}{{end}}{{end}}' '$net'" \
  || die "no network '$net' on $(dk3_where)"
