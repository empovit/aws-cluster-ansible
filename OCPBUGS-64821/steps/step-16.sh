#!/usr/bin/env bash
# Step 16: Deploy gpu-burn and verify it runs successfully with crun

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "16" "Deploy gpu-burn and verify it runs successfully with crun"

    if ! deploy_gpu_burn "gpu-burn"; then
        fail_with_resume "16" "Deploy gpu-burn and verify it runs successfully with crun" "gpu-burn deployment with crun failed. Check pod logs and events for details."
    fi
}

main "$@"

