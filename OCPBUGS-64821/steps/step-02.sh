#!/usr/bin/env bash
# Step 2: Check container runtime (expect runc)

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "2" "Check container runtime (expect runc)"

    local worker_node=$(oc --kubeconfig="${KUBECONFIG}" get nodes -l node-role.kubernetes.io/worker -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
    if [ -z "${worker_node}" ]; then
        fail_with_resume "2" "Check container runtime" "No worker nodes found. Make sure the cluster is installed and nodes are ready."
    fi

    if ! check_container_runtime "${worker_node}" "runc"; then
        fail_with_resume "2" "Check container runtime" "Container runtime check failed. Expected runc but found a different runtime."
    fi
}

main "$@"

