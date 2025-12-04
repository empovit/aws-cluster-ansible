#!/usr/bin/env bash

# Utility functions: logging and error handling

set -uo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

log_step() {
    echo -e "\n${GREEN}=== Step $1: $2 ===${NC}\n"
}

# Print error and exit with resume instructions
fail_with_resume() {
    local step_num="${1}"
    local step_name="${2}"
    local error_msg="${3}"

    echo ""
    log_error "=========================================="
    log_error "STEP ${step_num} FAILED: ${step_name}"
    log_error "=========================================="
    log_error ""
    log_error "Error: ${error_msg}"
    log_error ""
    log_error "To resume from this step after fixing the issue, run:"
    log_error "  ./run-test.sh --resume-from ${step_num}"
    log_error ""
    log_error "Or to start from a different step:"
    log_error "  ./run-test.sh --resume-from <step_number>"
    log_error ""
    log_error "Available steps:"
    log_error "  1: Install OpenShift cluster"
    log_error "  2: Check container runtime (expect runc)"
    log_error "  3: Install NFD operator"
    log_error "  4: Install GPU operator with CDI disabled"
    log_error "  5: Wait for ClusterPolicy to be ready"
    log_error "  6: Deploy gpu-burn and verify it runs successfully"
    log_error "  7: Delete gpu-burn pod"
    log_error "  8: Upgrade cluster to ${UPGRADE_VERSION}"
    log_error "  9: Verify container runtime is still runc"
    log_error "  10: Verify GPU operator is healthy and CDI is still disabled"
    log_error "  11: Deploy gpu-burn and verify it runs successfully after upgrade"
    log_error "  12: Delete gpu-burn pod"
    log_error "  13: Change container runtime to crun"
    log_error "  14: Verify container runtime is crun"
    log_error "  15: Deploy gpu-burn and verify it runs successfully with crun"
    log_error "  16: Scale out cluster by adding another GPU worker node"
    log_error "  17: Check container runtime on new node"
    log_error "  18: Deploy gpu-burn on new node and verify it runs successfully"
    log_error ""
    exit 1
}

