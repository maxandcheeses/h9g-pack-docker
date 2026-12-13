# shellcheck shell=bash
# The Docker host's guest verbs: lib/, its settings, then lib/dockerguests.sh (the
# flags each verb takes, the checks, the connection, and the dg_* verbs).
LIB=${HOMELAB_LIB:-$(cd "$(dirname "$0")/../../.." && pwd)/lib}
# shellcheck source=../../../lib/common.sh
source "$LIB/common.sh"
# shellcheck source=../../../lib/docker.sh
source "$LIB/docker.sh"
# shellcheck source=../../../lib/edit.sh
source "$LIB/edit.sh"

# shellcheck disable=SC2034  # read by lib/dockerguests.sh
DG_WHERE="Docker host" DG_HOST='' DG_PORT=${DOCKER_SSH_PORT:-22} DG_USER=${DOCKER_SSH_USER:-}
# shellcheck disable=SC2034
DG_TIMEOUT=${DOCKER_STOP_TIMEOUT:-120} DG_KINDS="docker"
# shellcheck source=../../../lib/dockerguests.sh
source "$LIB/dockerguests.sh"
