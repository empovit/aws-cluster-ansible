#!/usr/bin/env bash
# Step 19: Deploy gpu-burn on new node and verify it runs successfully

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "19" "Deploy gpu-burn on new node and verify it runs successfully"

    local new_worker_node=$(get_newest_worker_node)
    if [ -z "${new_worker_node}" ]; then
        fail_with_resume "19" "Deploy gpu-burn on new node and verify it runs successfully" "Could not find the newest worker node. Make sure step 17 completed successfully."
    fi

    if ! deploy_gpu_burn "gpu-burn-2" "${new_worker_node}"; then
        fail_with_resume "19" "Deploy gpu-burn on new node and verify it runs successfully" "gpu-burn deployment on new node failed. Check pod logs and events for details."
    fi
}

main "$@"

