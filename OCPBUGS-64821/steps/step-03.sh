#!/usr/bin/env bash
# Step 3: Install NFD operator

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "3" "Install NFD operator"

    if ! install_nfd_operator; then
        fail_with_resume "3" "Install NFD operator" "NFD operator installation failed. Check operator logs and CSV status."
    fi
}

main "$@"

