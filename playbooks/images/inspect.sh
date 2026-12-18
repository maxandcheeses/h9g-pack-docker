#!/usr/bin/env bash
# images inspect (playbook.json says what it takes).
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
img=$(image)
ssh_run "docker image inspect -f 'Id:       {{.Id}}
Tags:     {{range .RepoTags}}{{.}} {{end}}
Digests:  {{range .RepoDigests}}{{.}} {{end}}
Created:  {{.Created}}
Platform: {{.Os}}/{{.Architecture}}
Size:     {{.Size}} bytes
Ports:    {{range \$p, \$v := index .Config \"ExposedPorts\"}}{{\$p}} {{end}}
Volumes:  {{range \$p, \$v := index .Config \"Volumes\"}}{{\$p}} {{end}}
Cmd:      {{json .Config.Cmd}}' '$img'" || die "no image '$img' on $(dk3_where)"
printf 'Used by:  %s\n' "$(users "$img" | sed 's/^$/-/')"
