#!/usr/bin/env bash
# Step 6: Deploy gpu-burn and verify it runs successfully

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "6" "Deploy gpu-burn and verify it runs successfully"

    if ! deploy_gpu_burn "gpu-burn"; then
        fail_with_resume "6" "Deploy gpu-burn and verify it runs successfully" "gpu-burn deployment failed. Check pod logs and events for details."
    fi
}

main "$@"

