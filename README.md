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
