# h9g-pack-docker

A pack for [h9g](https://github.com/maxandcheeses/h9g), the k9s-style live view for your homelab: **Docker**
on any host. Containers, Compose projects, Cloudflare Tunnels, networks,
volumes and images, as tables you can act on.

It works on Docker hosts, on Unraid (its containers, Unraid templates
included), and inside Proxmox containers that run Docker: enter one with
Enter or `o` in h9g and these tables are there.

## What you get

| Playbook | In the live view | Actions (keys) |
| --- | --- | --- |
| `containers` | a host's guests (`docker/NAME`) | the guest keys: `u` start, `x` shut down, `^K` stop, `r` restart, `e` edit any setting, `l` logs, `s` shell, `d` describe; in `a`: reset, pull latest image (`update`), re-create (the same settings on the image its tag names now), raw (its compose file in your editor), rollback (the container the last edit kept), inspect, compose |
| `compose` (`stacks`) | `:compose` | `u` up, `r` restart, `^D` down, `p` plan, `v` show, `l` logs, `e` edit (your editor), `n` new, `c` create from a form, `t` tunnel; in `a`: pull, rollback, tunnel-add, tunnel-remove |
| `networks` | `:networks` | `n` create, `e` edit, `c` connect a container, `^D` remove; in `a`: disconnect |
| `volumes` | `:volumes` | `n` create, `e` edit, `^D` remove; in `a`: prune |
| `images` | `:images` | `n` pull, `e` edit tags, `^D` remove; in `a`: prune |
| `debug` | `a` on the host | read-only: overview, containers, unhealthy ones, networks, disk use, engine events, system log, dmesg, top, network |

Edits change things in place where Docker can. Where it can't, they
re-create the container and keep the old one for `rollback`. They also
update the file that owns the container (its compose file, or its Unraid
template), so the next deploy agrees. Settings a re-create couldn't carry
are refused rather than lost.

Logs take a time range, timestamps and the like in h9g's logs pane (`0`-`9`,
`t`); `l` with several containers marked follows all of them in one pane.

## Settings

Set these in h9g's `local.env` (`h9g info` shows where; its `local.env.example` lists them). Every action also gets the host it runs on (`TARGET_HOST`, `TARGET_PORT`, `TARGET_USER`, `TARGET_ALIAS`, `TARGET_KEY`, `TARGET_PLATFORM`) from h9g: the host you added with `n`, or picked from `~/.ssh/config`.

| Setting | What it is | Default |
| --- | --- | --- |
| `DOCKER_STACKS_DIR` | where your Compose projects live on a Docker host: one folder per project (unset: `:compose` says so) | — |
| `DOCKER_SSH_PORT / DOCKER_SSH_USER` | ssh to a Docker host, when not your ssh config's | 22 / root |
| `DOCKER_STOP_TIMEOUT` | seconds a clean stop waits before giving up | 120 |
| `UNRAID_HOST, UNRAID_STACKS_DIR` | an Unraid server, and its Compose projects | — |
| `UNRAID_STOP_TIMEOUT` | the same on Unraid | 120 |
| `PVE_CT_STACKS_DIR` | Compose projects inside Proxmox containers | `/opt/stacks` (h9g's defaults) |

A setting under a host's own name (`NAS_STACKS_DIR` for a host named `nas`)
can't be listed in advance, so it doesn't reach the pack. Use the
platform's (`DOCKER_STACKS_DIR`), or the action's input.

## Layout

`playbooks/<name>/playbook.json` says what each action takes and whether it
changes anything; one script per action. Shared code is in `lib/`:
`dk.sh` (the connection, sourced by every playbook), `docker.sh` (helpers),
`dkedit.py` (every edit's plan; built on h9g's `lib/edit.py`) and
`compose.py` (compose files from a form).

## Install

You need [h9g](https://github.com/maxandcheeses/h9g) (macOS, Debian, Alpine or Fedora; Python 3.9+, and
Docker or Podman for container mode). In its live view:

1. `:packs` lists `docker` among the packs h9g offers.
2. `n` on that row fetches it and shows the review: the commit h9g was
   tested with, what each playbook may read and reach.
3. **Trust** pins that commit. Nothing runs before you confirm, and a later
   commit isn't trusted until you review it the same way (`e` on the row
   fetches the newest).

Any other commit, tag or branch: `n` on the packs table with this
repository's URL. To read it yourself first:

```bash
git clone https://github.com/maxandcheeses/h9g-pack-docker.git && cd h9g-pack-docker
git log -p                                        # what you are about to trust
python3 -m homelab_cli.lint --pack docker         # in h9g's checkout: static checks; never runs it
```

Pack playbooks reach your hosts over ssh only once you allow it: in h9g's
`config/runtime.local.json`, set `"packs": true` on the `~/.ssh` mount (h9g's
README, Setup). Even then only the actions that name `ssh` in their `mounts`
get your keys.

## Safety

- **Every change shows its plan first**: the exact commands, in a confirm.
  Nothing changes until you pick Run (or Apply).
- **`debug` is read-only**: no restarts, writes or free-form commands, and
  nothing that wakes sleeping disks.
- **Sandboxed**: pack playbooks run in h9g's container, with this checkout and
  h9g's `lib/` read-only. Each action gets only the settings it names (from
  the list in `homelab-pack.json`), never your whole config.
- **Your access rules apply**: h9g's `config/access.local.json` can allow
  these playbooks `all`, `read-only` or `none`, per playbook or action.
- **No secrets in the repository**: hosts, addresses and credentials stay in
  your gitignored h9g config.

## Testing

`tests/fixtures/*.json` (6 fixtures) run this pack's playbooks
through h9g's engine against stand-in tools (`qm`, `docker`, `journalctl`...),
so nothing touches a real host:

```bash
python3 -m homelab_cli.testkit /path/to/h9g-pack-docker     # in h9g's checkout
```

Changes follow h9g's [docs/STANDARD.md](https://github.com/maxandcheeses/h9g/blob/main/docs/STANDARD.md)
(playbook.json, the keys, the guest verbs) and
[docs/PACKS.md](https://github.com/maxandcheeses/h9g/blob/main/docs/PACKS.md) (packs and their security
model). Every playbook change comes with a fixture where a stand-in host can
show it.

## License

Copyright (C) 2026 Maxwell Luong

This pack is free software: you can redistribute it and/or modify it under the
terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later
version. It is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
FOR A PARTICULAR PURPOSE. See [LICENSE](LICENSE) for the full text
(GPL-3.0-or-later).
