#!/usr/bin/env bash
# Step 12: Delete gpu-burn pod

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "12" "Delete gpu-burn pod"
    delete_gpu_burn "gpu-burn"
}

main "$@"

