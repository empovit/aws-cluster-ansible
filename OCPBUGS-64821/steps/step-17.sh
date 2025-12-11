#!/usr/bin/env bash
# Step 17: Scale out cluster by adding another GPU worker node

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "17" "Scale out cluster by adding another GPU worker node"

    if ! scale_out_worker; then
        fail_with_resume "17" "Scale out cluster by adding another GPU worker node" "Failed to scale out cluster. Check MachineSet status and node provisioning."
    fi
}

main "$@"

