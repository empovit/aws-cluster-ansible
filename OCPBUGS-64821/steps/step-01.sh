#!/usr/bin/env bash
# Step 1: Install OpenShift cluster with 3 control plane nodes and 1 GPU worker

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../lib/common.sh"

main() {
    log_step "1" "Install OpenShift cluster with 3 control plane nodes and 1 GPU worker"

    log_info "Target OpenShift version: ${INITIAL_VERSION}"
    log_info "Installing cluster using ansible playbook..."
    log_info "The playbook will use 'oc adm release info' to get the release image"
    log_info "and set OPENSHIFT_INSTALL_RELEASE_IMAGE_OVERRIDE automatically"

    if ! ansible-playbook "${REPO_ROOT}/create-cluster.yml" \
        -e "@${REPO_ROOT}/sensitive-vars.yml" \
        -e openshift_version="${INITIAL_VERSION}" \
        -e cluster_type=ha \
        -e worker_count=${WORKER_COUNT} \
        -e machine_type="${WORKER_MACHINE_TYPE}" \
        -e tech_preview=false \
        -e aws_region=us-east-1 \
        -e cluster_name="${CLUSTER_NAME}"; then
        fail_with_resume "1" "Install OpenShift cluster" "Cluster installation failed. Check ansible playbook output above for details."
    fi

    export KUBECONFIG="${KUBECONFIG}"
    check_cluster_access

    # Verify the correct version was installed
    log_info "Verifying installed OpenShift version..."
    if ! verify_cluster_version "${INITIAL_VERSION}"; then
        fail_with_resume "1" "Install OpenShift cluster" "Cluster was installed but version verification failed. Expected ${INITIAL_VERSION}"
    fi

    log_info "✓ Cluster successfully installed with correct version: ${INITIAL_VERSION}"
}

main "$@"

