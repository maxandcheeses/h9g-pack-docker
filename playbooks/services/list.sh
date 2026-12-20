#!/usr/bin/env bash
# services list (playbook.json says what it takes): every service of the
# compose file with its containers: SERVICE IMAGE REPLICAS PORTS STATUS.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/h9g-services.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
ssh_run "$(compose config --format json)" >"$tmp/config.json" \
  || die "docker compose can't read the compose file of '$STACK' (above)"
ssh_run "$(compose ps -a --format "'{{.Service}}{{\"\\t\"}}{{.State}}{{\"\\t\"}}{{.Ports}}'")" >"$tmp/ps"
# Joined here, never on the host: each service, its containers running of
# all, and the host ports they publish (once each, without the address).
python3 - "$tmp/config.json" "$tmp/ps" <<'PY'
import json, sys
services = json.load(open(sys.argv[1])).get("services") or {}
ps = {}
for line in open(sys.argv[2]):
    f = line.rstrip("\n").split("\t")
    if len(f) >= 2 and f[0]:
        ps.setdefault(f[0], []).append(f)
for name in sorted(set(services) | set(ps)):
    s, cs = services.get(name) or {}, ps.get(name, [])
    image = s.get("image") or ("(build)" if s.get("build") else "-")
    up = sum(1 for c in cs if c[1] == "running")
    ports = []
    for c in cs:
        for p in (c[2] if len(c) > 2 else "").split(","):
            outer, arrow, inner = p.strip().partition("->")
            v = outer.rsplit(":", 1)[-1] + "->" + inner if arrow else ""
            if v and v not in ports:
                ports.append(v)
    status = "not created" if not cs else "running" if up == len(cs) else "exited" if not up else "partial"
    row = [name, image, f"{up}/{len(cs)}", ",".join(ports) or "-", status]
    print("::h9g row\t" + "\t".join(x.replace("\t", " ").replace("\n", " ") for x in row))
PY
