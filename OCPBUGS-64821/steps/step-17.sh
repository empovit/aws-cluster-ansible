#!/usr/bin/env bash
# Step 17: Check container runtime on new node

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "17" "Check container runtime on new node"

    local new_worker_node=$(get_newest_worker_node)
    if [ -z "${new_worker_node}" ]; then
        fail_with_resume "17" "Check container runtime on new node" "Could not find the newest worker node. Make sure step 16 completed successfully."
    fi

    if ! check_container_runtime "${new_worker_node}" "crun"; then
        fail_with_resume "17" "Check container runtime on new node" "Container runtime check on new node failed. Expected crun but found a different runtime."
    fi
    log_info "Container runtime on new node ${new_worker_node}: crun"

    # Get runtime version
    local runtime_version=$(oc --kubeconfig="${KUBECONFIG}" debug "node/${new_worker_node}" \
        --image=quay.io/openshift/origin-debug:latest \
        -- chroot /host /bin/bash -c "crun --version 2>/dev/null | head -1 || echo 'unknown'" 2>/dev/null || echo "unknown")
    log_info "Container runtime version on new node: ${runtime_version}"
}

main "$@"

