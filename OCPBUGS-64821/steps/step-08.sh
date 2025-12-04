#!/usr/bin/env bash
# Step 8: Upgrade cluster to target version

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "8" "Upgrade cluster to ${UPGRADE_VERSION}"

    if ! upgrade_cluster "${UPGRADE_VERSION}"; then
        fail_with_resume "8" "Upgrade cluster to ${UPGRADE_VERSION}" "Cluster upgrade failed or did not complete within the timeout period. Check ClusterVersion status."
    fi

    # Verify the correct version was installed
    log_info "Verifying upgraded OpenShift version..."
    if ! verify_cluster_version "${UPGRADE_VERSION}"; then
        fail_with_resume "8" "Upgrade cluster to ${UPGRADE_VERSION}" "Cluster was upgraded but version verification failed. Expected ${UPGRADE_VERSION}"
    fi

    log_info "✓ Cluster successfully upgraded to: ${UPGRADE_VERSION}"
}

main "$@"

