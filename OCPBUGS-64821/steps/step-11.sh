#!/usr/bin/env bash
# Step 11: Deploy gpu-burn and verify it runs successfully after upgrade

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "11" "Deploy gpu-burn and verify it runs successfully after upgrade"

    if ! deploy_gpu_burn "gpu-burn"; then
        fail_with_resume "11" "Deploy gpu-burn and verify it runs successfully after upgrade" "gpu-burn deployment after upgrade failed. Check pod logs and events for details."
    fi
}

main "$@"

