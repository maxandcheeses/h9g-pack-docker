# docker

An h9g playbook pack: Docker hosts, Unraid and Docker in Proxmox containers: containers, compose projects, Cloudflare tunnels, networks, volumes, images.

Its playbooks are rows in the live view's action menu (`a`) on Docker hosts
and Unraid hosts, and in any context h9g enters that has Docker (a Proxmox
container: `h9g <host> ct/ID compose list`; docs/STANDARD.md §7.10 in h9g). A
running container is a context too (`enter`: `docker exec`).

v3 playbooks (`playbook.json`, docs/STANDARD.md §15 in h9g), each a table in
the live view (`:networks`...) with keys for its actions; every change shows
its plan and runs after Apply:

- `compose` (also `stacks`): Docker Compose projects: status, compose file, plan, up, pull, restart,
  down, logs, edit (your editor), new, rollback; a new project from a form
  (create); Cloudflare Tunnels (tunnel, tunnel-add, tunnel-remove)
- `networks`: inspect, create, edit, connect/disconnect a container, remove
- `volumes`: inspect, create, edit, remove, remove the unused ones
- `images`: inspect, pull, edit tags, remove, remove the dangling or unused ones
- `debug`: read-only checks (engine, containers, health, networks, disk, events)

- `containers` (hidden): the host's Docker containers are its guests
  (`docker/NAME`): the guest verbs (start, stop, logs, shell, edit...),
  plus raw, rollback, update and compose

Its code is in `lib/`: `dk.sh` (what every playbook sources: the
connection, `dk3_*`), `docker.sh` (the Docker helpers: validators, lists,
describe), `dkedit.py` (every edit's plan: containers, compose files,
Unraid templates, networks, volumes, image tags; it imports h9g's
`lib/edit.py`) and `compose.py` (compose files from a form).

## Installing

h9g's live view offers it: `:packs` lists `docker` as available, and `n` on
that row shows its review at the commit h9g was tested with and trusts it
once you confirm. Any other commit: `n` on the packs table with this
repository's URL and a tag, branch or commit. To check it yourself first:

```bash
git clone <this repository's URL> && cd h9g-pack-docker
git log -p                                            # what you are about to trust
python3 -m homelab_cli.lint --pack docker   # in h9g's checkout: static checks; never runs it
```

## What it can reach

Pack playbooks run in h9g's container with this checkout and h9g's `lib/`
read-only. They get only the settings listed in `homelab-pack.json` (`env`).
To reach your hosts over ssh they need your keys: set `"packs": true` on the
`~/.ssh` mount in your h9g `runtime.json` (`h9g info` shows where).

Settings a host has under its own name (`NAS_STACKS_DIR` for a host named
`nas`) can't be listed in advance, so they don't reach the pack: name hosts
after their platform (`unraid`, `pve`) or pass the matching flag.
