#!/usr/bin/env bash
# Step 14: Verify container runtime is crun

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "14" "Verify container runtime is crun"

    local worker_node=$(oc --kubeconfig="${KUBECONFIG}" get nodes -l node-role.kubernetes.io/worker -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
    if [ -z "${worker_node}" ]; then
        fail_with_resume "14" "Verify container runtime is crun" "No worker nodes found."
    fi

    if ! check_container_runtime "${worker_node}" "crun"; then
        fail_with_resume "14" "Verify container runtime is crun" "Container runtime is not crun. Expected crun but found a different runtime."
    fi
}

main "$@"

