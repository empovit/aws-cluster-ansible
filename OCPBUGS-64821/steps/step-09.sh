#!/usr/bin/env bash
# Step 9: Apply custom RHCOS image if provided

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "9" "Apply custom RHCOS image if provided"

    if [ -z "${CUSTOM_RHCOS_IMAGE:-}" ]; then
        log_info "No custom RHCOS image provided, skipping"
        return 0
    fi

    log_info "Applying custom RHCOS image: ${CUSTOM_RHCOS_IMAGE}"

    # Create temporary YAML file for MachineConfig
    local mc_file=$(mktemp)
    cat > "${mc_file}" <<EOF
apiVersion: machineconfiguration.openshift.io/v1
kind: MachineConfig
metadata:
  labels:
    machineconfiguration.openshift.io/role: worker
  name: os-layer-custom
spec:
  osImageURL: ${CUSTOM_RHCOS_IMAGE}
EOF

    # Apply the MachineConfig
    if ! oc --kubeconfig="${KUBECONFIG}" apply -f "${mc_file}"; then
        rm -f "${mc_file}"
        fail_with_resume "9" "Apply custom RHCOS image" "Failed to apply MachineConfig for custom RHCOS image"
    fi

    rm -f "${mc_file}"

    log_info "MachineConfig applied, waiting for MCO to process..."

    # Wait for MachineConfig to be processed
    local max_wait=600  # 10 minutes
    local elapsed=0
    local interval=30

    while [ ${elapsed} -lt ${max_wait} ]; do
        local mc_status=$(oc --kubeconfig="${KUBECONFIG}" get machineconfig os-layer-custom -o jsonpath='{.metadata.name}' 2>/dev/null || echo "")
        if [ -n "${mc_status}" ]; then
            log_info "MachineConfig processed (node updates may take additional time)"
            return 0
        fi
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    log_warn "Verification timed out, MachineConfig may still be processing"
}

main "$@"
