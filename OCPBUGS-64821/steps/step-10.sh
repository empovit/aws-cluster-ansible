#!/usr/bin/env bash
# Step 10: Verify GPU operator is healthy and CDI is still disabled

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "10" "Verify GPU operator is healthy and CDI is still disabled"

    if ! wait_for_cluster_policy_ready; then
        fail_with_resume "10" "Verify GPU operator is healthy and CDI is still disabled" "ClusterPolicy is not ready after upgrade. Check ClusterPolicy status and GPU operator pods."
    fi

    local cdi_enabled=$(oc --kubeconfig="${KUBECONFIG}" get clusterpolicy -n nvidia-gpu-operator -o jsonpath='{.items[0].spec.cdi.enabled}' 2>/dev/null || echo "true")
    if [ "${cdi_enabled}" != "false" ]; then
        fail_with_resume "10" "Verify GPU operator is healthy and CDI is still disabled" "CDI is not disabled after upgrade. Current value: ${cdi_enabled}. Expected: false"
    fi
    log_info "GPU operator is healthy and CDI is still disabled"
}

main "$@"

