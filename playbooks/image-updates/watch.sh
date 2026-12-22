#!/usr/bin/env bash
# image-updates watch (playbook.json says what it takes; h9g STANDARD.md
# §7.11): a warning for each image with an update, or pulled and not running.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
facts=$(mktemp "${TMPDIR:-/tmp}/h9g-iu.XXXXXX")
trap 'rm -f "$facts"' EXIT
iu_facts >"$facts"
n=0 found=0
while IFS=$'\t' read -r img who st _ _ _; do
  n=$((n + 1))
  case "$st" in
    'update available') found=1; h9g_check warn "an update for $img ($who)" "$img" ;;
    'pulled, not running') found=1; h9g_check warn "$img pulled, $who not re-created on it" "$img" ;;
  esac
done < <(iu_join "$facts")
[ "$found" = 1 ] || h9g_check ok "$n image(s): no updates found"
