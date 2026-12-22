#!/usr/bin/env bash
# image-updates list (playbook.json says what it takes; h9g keeps its output
# for its "cache" time, so the registries are asked seldom): each image a
# container runs, and whether its tag points somewhere newer now.
set -euo pipefail
# shellcheck source=_lib.sh
source "$(dirname "$0")/_lib.sh"
facts=$(mktemp "${TMPDIR:-/tmp}/h9g-iu.XXXXXX")
trap 'rm -f "$facts"' EXIT
iu_facts >"$facts"
iu_join "$facts" | while IFS=$'\t' read -r img who st loc rem at; do
  h9g_row "$img" "$who" "$st" "$loc" "$rem" "$at"
done
