# shellcheck shell=bash
# shellcheck disable=SC2034  # DBG_* are read by lib/debug.sh
# What the Docker host debug actions share: the pack's lib/dk.sh, lib/debug.sh,
# their inputs as DBG_* values, and the connection. Every action only reads:
# nothing restarts, writes, or wakes sleeping disks.
# shellcheck source=../../lib/dk.sh
source "$(dirname "$0")/../../lib/dk.sh"
# shellcheck source=/dev/null
source "$LIB/debug.sh"
DBG_LINES=${H9G_IN_LINES:-50}
DBG_UNIT=${H9G_IN_UNIT:-}
DBG_LOG_MODE=${H9G_IN_MODE:-}
DBG_DMESG=${H9G_IN_DMESG:-}
DBG_SINCE=${H9G_IN_SINCE:-}
DBG_TIMESTAMPS=${H9G_IN_TIMESTAMPS:-0}
DBG_PREVIOUS=${H9G_IN_PREVIOUS:-0}
dk3_connect
info "using ${SSH_DEST}${SSH_PORT:+ port $SSH_PORT}"
