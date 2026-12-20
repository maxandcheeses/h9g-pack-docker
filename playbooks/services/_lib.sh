# shellcheck shell=bash
# shellcheck disable=SC2034  # FILE, WORK, OVERRIDE, SERVICE are read by the actions
# What the services actions share (h9g STANDARD.md §7.2.5): the pack's
# lib/dk.sh, the connection (the project's context has none of its own: the
# host's, or the CT's it is in), the project from H9G_CONTEXT (DK_PROJECT),
# its compose files, and compose command lines for one service.
# shellcheck source=../../lib/dk.sh
source "$(dirname "$0")/../../lib/dk.sh"
dk3_connect
dk_compose_require
DIR='' STACK='' FILE='' WORK='' OVERRIDE='' SERVICE=''
dk_stacks_dir
[ -n "$DK_PROJECT" ] || h9g_refuse "run it inside a compose project: h9g <host> project/NAME services"
dk_valid_name "$DK_PROJECT" || h9g_refuse "not a project name: $DK_PROJECT"
STACK=$DK_PROJECT
dk_need_stack

# compose ARGS -> the command line for the project, run from its folder (so
# .env applies), with its override file when it has one.
compose() { printf "cd '%s' && docker compose -p '%s' %s %s" "$WORK" "$STACK" "$(dk_compose_files)" "$*"; }

# need_service -> SERVICE: the row's, checked as a name.
need_service() { SERVICE=$(dk3_target service); }
