# shellcheck shell=bash
# What the image-updates actions share (h9g STANDARD.md §7.2.6): the pack's
# lib/dk.sh, the connection, and what the host knows about its containers'
# images: what each container runs, the image's digests here, and the
# registry's digest for its tag now (docker buildx imagetools; on Unraid
# without buildx, its own update check).
# shellcheck source=../../lib/dk.sh
source "$(dirname "$0")/../../lib/dk.sh"
dk3_connect

# iu_facts -> lines, tab-separated: C REF NAME IMAGE-ID (each container),
# L REF ID DIGESTS (each image, its repo digests space-separated), R REF
# DIGEST|ERR:why (the registry's), U REF true|false (Unraid's check), and
# N EPOCH (when). Only reads; the registry is asked once per image.
iu_facts() {
  ssh_script <<'REMOTE'
printf 'N\t%s\n' "$(date +%s)"
ids=$(docker ps -aq 2>/dev/null)
[ -n "$ids" ] || exit 0
docker inspect -f 'C{{"\t"}}{{.Config.Image}}{{"\t"}}{{.Name}}{{"\t"}}{{.Image}}' $ids 2>/dev/null
bx=0; docker buildx version >/dev/null 2>&1 && bx=1
to=''; command -v timeout >/dev/null 2>&1 && to='timeout 20'
f=/var/lib/docker/unraid-update-status.json
if [ "$bx" = 0 ] && [ -r "$f" ] && command -v php >/dev/null 2>&1; then
  php -r '$s = json_decode((string) file_get_contents($argv[1]), true);
          foreach ((array) $s as $k => $v) if (is_array($v) && isset($v["status"])) echo "U\t$k\t" . $v["status"] . "\n";' "$f" 2>/dev/null
fi
docker inspect -f '{{.Config.Image}}' $ids 2>/dev/null | sort -u | while IFS= read -r ref; do
  [ -n "$ref" ] || continue
  printf 'L\t%s\t%s\t%s\n' "$ref" "$(docker image inspect -f '{{.Id}}' "$ref" 2>/dev/null)" \
    "$(docker image inspect -f '{{range .RepoDigests}}{{.}} {{end}}' "$ref" 2>/dev/null)"
  case "$ref" in *@*) continue ;; esac
  if [ "$bx" = 1 ]; then
    if out=$($to docker buildx imagetools inspect "$ref" --format '{{json .Manifest}}' 2>&1); then
      d=$(printf '%s\n' "$out" | sed -n 's/.*"digest": *"\(sha256:[0-9a-f]*\)".*/\1/p' | head -n 1)
      printf 'R\t%s\t%s\n' "$ref" "${d:-ERR:no digest in the answer}"
    else
      printf 'R\t%s\tERR:%s\n' "$ref" "$(printf '%s' "$out" | tail -n 1 | tr '\t' ' ' | cut -c1-120)"
    fi
  fi
done
REMOTE
}

# iu_join FACTS -> one line per image, tab-separated: IMAGE CONTAINERS STATUS
# LOCAL REMOTE CHECKED. STATUS: up to date, update available, pulled (not
# running: a container runs an older image than its tag), pinned (a
# digest), local (never pulled: built here), unknown: why.
iu_join() {
  python3 -c '
import sys
now, cs, local, remote, unraid = "", {}, {}, {}, {}
for line in open(sys.argv[1]):
    f = line.rstrip("\n").split("\t")
    if f[0] == "N" and len(f) > 1: now = f[1]
    elif f[0] == "C" and len(f) > 3: cs.setdefault(f[1], []).append((f[2].lstrip("/"), f[3]))
    elif f[0] == "L" and len(f) > 3: local[f[1]] = (f[2], {d.split("@", 1)[1] for d in f[3].split() if "@" in d})
    elif f[0] == "R" and len(f) > 2: remote[f[1]] = f[2]
    elif f[0] == "U" and len(f) > 2: unraid[f[1]] = f[2]
def tagged(r):
    return r if "@" in r or ":" in r.rsplit("/", 1)[-1] else r + ":latest"
short = lambda d: d.split(":", 1)[-1][:12] if d else "-"
for ref in sorted(cs):
    lid, digests = local.get(ref, ("", set()))
    stale = any(img != lid for _, img in cs[ref]) if lid else False
    r = remote.get(ref, "")
    if "@" in ref:
        status = "pinned"
    elif not digests:
        status = "local"
    elif r.startswith("sha256:"):
        status = "update available" if r not in digests else "pulled, not running" if stale else "up to date"
    elif tagged(ref) in unraid:
        status = "update available" if unraid[tagged(ref)] == "false" else "pulled, not running" if stale else "up to date"
    else:
        status = "unknown: " + (r[4:] if r.startswith("ERR:") else "no docker buildx here to ask the registry")
    row = [ref, ",".join(sorted(n for n, _ in cs[ref])), status, short(sorted(digests)[0] if digests else ""),
           short(r) if r.startswith("sha256:") else "-", now]
    print("\t".join(x.replace("\t", " ") for x in row))
' "$1"
}
