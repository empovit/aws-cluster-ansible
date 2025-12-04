#!/usr/bin/env bash
# Step 9: Verify container runtime is still runc

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "9" "Verify container runtime is still runc after upgrade"

    local worker_node=$(oc --kubeconfig="${KUBECONFIG}" get nodes -l node-role.kubernetes.io/worker -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
    if [ -z "${worker_node}" ]; then
        fail_with_resume "9" "Verify container runtime is still runc" "No worker nodes found."
    fi

    if ! check_container_runtime "${worker_node}" "runc"; then
        fail_with_resume "9" "Verify container runtime is still runc" "Container runtime check after upgrade failed. Expected runc but found a different runtime."
    fi
}

main "$@"
