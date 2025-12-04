#!/usr/bin/env bash
# Step 4: Install GPU operator with CDI disabled

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "4" "Install GPU operator with CDI disabled"

    if ! install_gpu_operator; then
        fail_with_resume "4" "Install GPU operator with CDI disabled" "GPU operator installation failed. Check operator logs and CSV status."
    fi
}

main "$@"

