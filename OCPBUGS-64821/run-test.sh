#!/usr/bin/env bash

set -uo pipefail

# OCPBUGS-64821 Test Automation
# This script automates the test scenario for container runtime compatibility
# with NVIDIA GPU operator across OpenShift upgrades and runtime changes.
#
# Usage:
#   ./run-test.sh                    # Run all steps from the beginning
#   ./run-test.sh --resume-from 5    # Resume from step 5
#   ./run-test.sh --start-from 5     # Alias for --resume-from

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STEPS_DIR="${SCRIPT_DIR}/steps"

# Source common functions
source "${SCRIPT_DIR}/lib/common.sh"

# Resume from step (default: 1)
START_FROM_STEP=1

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --resume-from|--start-from)
                START_FROM_STEP="$2"
                if ! [[ "${START_FROM_STEP}" =~ ^[0-9]+$ ]] || [ "${START_FROM_STEP}" -lt 1 ] || [ "${START_FROM_STEP}" -gt 19 ]; then
                    log_error "Invalid step number: ${START_FROM_STEP}. Must be between 1 and 19."
                    exit 1
                fi
                shift 2
                ;;
            -h|--help)
                echo "Usage: $0 [OPTIONS]"
                echo ""
                echo "Options:"
                echo "  --resume-from STEP    Resume execution from the specified step (1-19)"
                echo "  --start-from STEP     Alias for --resume-from"
                echo "  -h, --help           Show this help message"
                echo ""
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                log_error "Use --help for usage information"
                exit 1
                ;;
        esac
    done
}

# Run a specific step
run_step() {
    local step_num="${1}"
    local step_file="${STEPS_DIR}/step-$(printf "%02d" ${step_num}).sh"

    if [ ! -f "${step_file}" ]; then
        log_error "Step file not found: ${step_file}"
        exit 1
    fi

    # Make sure step file is executable
    chmod +x "${step_file}"

    # Run the step
    "${step_file}" || {
        # The step script will call fail_with_resume, but we need to exit here too
        exit 1
    }
}

# Main execution
main() {
    parse_args "$@"

    log_info "Starting OCPBUGS-64821 test automation"
    log_info "Cluster: ${CLUSTER_NAME}"
    log_info "Initial version: ${INITIAL_VERSION}"
    log_info "Upgrade version: ${UPGRADE_VERSION}"
    echo ""

    # Validate upgrade path before starting (only if starting from step 1)
    if [ "${START_FROM_STEP}" -eq 1 ]; then
        log_info "=== Pre-installation Validation ==="
        if ! validate_upgrade_path "${INITIAL_VERSION}" "${UPGRADE_VERSION}"; then
            log_error "Upgrade path validation failed"
            log_error "Please choose different versions or check the upgrade graph"
            exit 1
        fi
        echo ""
    fi

    if [ "${START_FROM_STEP}" -gt 1 ]; then
        log_warn "Resuming from step ${START_FROM_STEP}"
        log_warn "Make sure the cluster is in the expected state for this step"
        export KUBECONFIG="${KUBECONFIG}"
    fi

    # Run steps from START_FROM_STEP to 19
    for step in $(seq ${START_FROM_STEP} 19); do
        run_step "${step}"
    done

    log_info "All test steps completed successfully!"
}

# Run main function
main "$@"
