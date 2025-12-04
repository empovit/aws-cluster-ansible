#!/usr/bin/env bash
# Step 5: Wait for ClusterPolicy to be ready

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "5" "Wait for ClusterPolicy to be ready"

    if ! wait_for_cluster_policy_ready; then
        fail_with_resume "5" "Wait for ClusterPolicy to be ready" "ClusterPolicy did not become ready within the timeout period. Check ClusterPolicy status and GPU operator pods."
    fi

    # Verify CDI is disabled
    local cdi_enabled=$(oc --kubeconfig="${KUBECONFIG}" get clusterpolicy -n nvidia-gpu-operator -o jsonpath='{.items[0].spec.cdi.enabled}' 2>/dev/null || echo "true")
    if [ "${cdi_enabled}" != "false" ]; then
        fail_with_resume "5" "Wait for ClusterPolicy to be ready" "CDI is not disabled. Current value: ${cdi_enabled}. Expected: false"
    fi
    log_info "CDI is disabled as expected"
}

main "$@"

