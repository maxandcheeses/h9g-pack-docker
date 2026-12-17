# docker

An h9g playbook pack: Docker hosts, Unraid and Docker in Proxmox containers: containers, stacks, compose files, Cloudflare tunnels, networks, volumes, images.

Its playbooks are on the `docker` page, so they are commands on Docker hosts, Unraid hosts, and (stack, compose, tunnel) Proxmox containers
(`h9g <host> <command>`) and rows in the live view's action menu (`a`).

- `compose`
- `container`
- `debug`
- `guests`
- `images`
- `networks`
- `stack`
- `tunnel`
- `volumes`

## Installing

```bash
git submodule add -- <this repository's URL> packs/docker
git -C packs/docker log -p                    # review what you are about to trust
python3 -m homelab_cli.lint --pack docker     # static checks; never runs it
git -C packs/docker rev-parse HEAD            # the commit to trust
```

Then add that commit to `config/trusted-packs.json` (see h9g's docs/PACKS.md).

## What it can reach

Pack playbooks run in h9g's container with this checkout and h9g's `lib/`
read-only. They get only the settings listed in `homelab-pack.json` (`env`).
To reach your hosts over ssh they need your keys: set `"packs": true` on the
`~/.ssh` mount in h9g's `config/runtime.local.json`.

Settings a host has under its own name (`NAS_STACKS_DIR` for a host named
`nas`) can't be listed in advance, so they don't reach the pack: name hosts
after their platform (`unraid`, `pve`) or pass the matching flag.
