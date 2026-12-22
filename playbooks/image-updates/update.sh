#!/usr/bin/env bash
# image-updates update (playbook.json says what it takes): pull each image
# given (the marked rows), then re-create what runs it: a compose service
# through its project (up -d --no-deps), an Unraid template container with
# Unraid's own update_container. Any other container is named: it keeps its
# image until it is re-created (e on it). One plan for all of them.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
images=()
while IFS= read -r i; do
  [ -n "$i" ] || continue
  dk_valid_image "$i" || h9g_refuse "--image: not an image name: $i"
  case "$i" in *@*) h9g_refuse "--image: $i is pinned to a digest: change its tag instead" ;; esac
  images+=("$i")
done <<<"${H9G_IN_IMAGE:-}"
[ ${#images[@]} -gt 0 ] || h9g_refuse "--image: which images? (mark rows, or give --image)"
UPDATER=/usr/local/emhttp/plugins/dynamix.docker.manager/scripts/update_container
facts=$(ssh_script <<REMOTE
ids=\$(docker ps -aq 2>/dev/null)
[ -z "\$ids" ] || docker inspect -f '{{.Name}}{{"\t"}}{{.Config.Image}}{{"\t"}}{{index .Config.Labels "com.docker.compose.project"}}{{"\t"}}{{index .Config.Labels "com.docker.compose.service"}}{{"\t"}}{{index .Config.Labels "com.docker.compose.project.working_dir"}}{{"\t"}}{{index .Config.Labels "com.docker.compose.project.config_files"}}' \$ids 2>/dev/null | sed 's#^/##'
if [ -x '$UPDATER' ]; then for t in /boot/config/plugins/dockerMan/templates-user/my-*.xml; do [ -f "\$t" ] && printf 'T\t%s\n' "\$(basename "\$t" .xml | cut -c4-)"; done; fi
REMOTE
)
# Lines: CMD<TAB>command, or NOTE<TAB>text; refused (exit 2) on an unsafe name or path.
plan=$(printf '%s\n' "$facts" | python3 -c '
import re, shlex, sys
want, updater = sys.argv[2:], sys.argv[1]
safe_name = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.-]*$")
safe_path = re.compile(r"^/[A-Za-z0-9_./@:+-]*$")
tpl, rows = set(), []
for line in sys.stdin:
    f = line.rstrip("\n").split("\t")
    if f[0] == "T" and len(f) > 1: tpl.add(f[1])
    elif len(f) >= 6: rows.append(f)
q = shlex.quote
pulls, groups, unraid, notes = [], {}, [], []
for img in want:
    users = [r for r in rows if r[1] == img]
    pulls.append(f"docker pull {q(img)}")
    if not users:
        notes.append(f"no container runs {img}: only pulled")
    for name, _, proj, svc, wd, files in users:
        if not safe_name.match(name):
            sys.exit(f"h9g: container name {name!r} is unusual: update it by hand")
        if proj and svc and wd and files:
            fs = [p if p.startswith("/") else wd.rstrip("/") + "/" + p for p in files.split(",")]
            if not (safe_name.match(proj) and safe_name.match(svc) and all(safe_path.match(p) and ".." not in p for p in fs + [wd])):
                sys.exit(f"h9g: compose project {proj!r} of {name} has unusual names or paths: update it by hand")
            g = groups.setdefault((wd, tuple(fs), proj), [])
            if svc not in g: g.append(svc)
        elif name in tpl:
            unraid.append(name)
        else:
            notes.append(f"{name} keeps running the old {img} until it is re-created (e on it)")
cmds = list(dict.fromkeys(pulls))
for (wd, fs, proj), svcs in groups.items():
    cmds.append(f"cd {q(wd)} && docker compose -p {q(proj)} " + " ".join("-f " + q(p) for p in fs)
                + " up -d --no-deps " + " ".join(q(s) for s in svcs))
cmds += [f"{updater} {q(n)}" for n in unraid]
for c in cmds: print("CMD\t" + c)
for n in notes: print("NOTE\t" + n)
' "$UPDATER" "${images[@]}") || exit 2
cmds=()
while IFS=$'\t' read -r kind text; do
  case "$kind" in
    CMD) cmds+=("$text") ;;
    NOTE) info "$text" ;;
  esac
done <<<"$plan"
if h9g_planning; then
  echo "Update ${#images[@]} image(s) on $(dk3_where): pull, then re-create what runs them"
  for c in "${cmds[@]}"; do h9g_plan "$c"; done
  exit 0
fi
n=0
for c in "${cmds[@]}"; do
  n=$((n + 1))
  h9g_progress "$n" "${#cmds[@]}" "$c"
  ssh_run "$c"
done
ok "updated ${#images[@]} image(s)"
