# shellcheck shell=bash
# The Docker host debug actions' shared start: lib/, and how they connect.
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/debug.sh
source "$LIB/debug.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"

# connect -> the target (asked, or from the flags), checked with ssh.
connect() {
  dk_target
  info "using ${SSH_DEST}${SSH_PORT:+ port $SSH_PORT}"
}
