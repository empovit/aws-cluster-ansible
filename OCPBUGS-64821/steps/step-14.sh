#!/usr/bin/env bash
# Step 14: Change container runtime to crun

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "14" "Change container runtime to crun"

    if ! change_runtime_to_crun; then
        fail_with_resume "14" "Change container runtime to crun" "Failed to change runtime to crun. Check MachineConfig status and node conditions."
    fi
}

main "$@"

