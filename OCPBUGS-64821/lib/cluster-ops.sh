#!/usr/bin/env bash

# Cluster operations: access, version, upgrade, scaling

set -uo pipefail

# Get release image for a specific OpenShift version
get_release_image() {
    local version="${1}"
    log_info "Getting release image for OpenShift ${version}..."

    # Use oc adm release info to get the release image
    local release_image=$(oc adm release info "${version}" --output=json 2>/dev/null | jq -r '.image' 2>/dev/null)

    if [ -z "${release_image}" ] || [ "${release_image}" = "null" ]; then
        log_error "Failed to get release image for version ${version}"
        log_error "Make sure 'oc' is installed and you have network connectivity"
        return 1
    fi

    log_info "Release image: ${release_image}"
    echo "${release_image}"
    return 0
}

# Verify cluster is running the expected OpenShift version
verify_cluster_version() {
    local expected_version="${1}"
    log_info "Verifying cluster is running OpenShift ${expected_version}..."

    # Get the current cluster version
    local actual_version=$(oc --kubeconfig="${KUBECONFIG}" get clusterversion version -o jsonpath='{.status.desired.version}' 2>/dev/null)

    if [ -z "${actual_version}" ]; then
        log_error "Failed to get cluster version"
        return 1
    fi

    log_info "Cluster version: ${actual_version}"

    # Compare versions (exact match)
    if [ "${actual_version}" = "${expected_version}" ]; then
        log_info "✓ Cluster version matches expected version: ${expected_version}"
        return 0
    else
        log_error "✗ Version mismatch!"
        log_error "  Expected: ${expected_version}"
        log_error "  Actual:   ${actual_version}"
        return 1
    fi
}

# Check if KUBECONFIG is set and cluster is accessible
check_cluster_access() {
    log_info "Checking cluster access..."
    if ! oc --kubeconfig="${KUBECONFIG}" get nodes &>/dev/null; then
        log_error "Cannot access cluster. Please check KUBECONFIG."
        exit 1
    fi
    log_info "Cluster access verified"
}

# Upgrade cluster
upgrade_cluster() {
    local target_version="${1}"
    log_info "Upgrading cluster to ${target_version}..."

    # Use oc adm upgrade to upgrade the cluster
    log_info "Starting cluster upgrade..."
    oc --kubeconfig="${KUBECONFIG}" adm upgrade --to="${target_version}" || {
        log_error "Failed to initiate cluster upgrade"
        return 1
    }

    log_info "Waiting for cluster upgrade to complete..."
    # Wait for upgrade to complete
    local max_wait=3600  # 60 minutes
    local elapsed=0
    local interval=60

    while [ ${elapsed} -lt ${max_wait} ]; do
        local version=$(oc --kubeconfig="${KUBECONFIG}" get clusterversion version -o jsonpath='{.status.desired.version}' 2>/dev/null || echo "")
        local history=$(oc --kubeconfig="${KUBECONFIG}" get clusterversion version -o jsonpath='{.status.history[?(@.state=="Completed")].version}' 2>/dev/null || echo "")

        if echo "${history}" | grep -qF "${target_version}"; then
            log_info "Cluster upgrade completed to ${target_version}"
            return 0
        fi

        log_info "Current version: ${version}, waiting for upgrade to complete..."
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    log_error "Cluster upgrade did not complete within ${max_wait} seconds"
    return 1
}

# Scale out cluster by adding another GPU worker
scale_out_worker() {
    log_info "Scaling out cluster by adding another GPU worker node..."

    # Get the existing machineset for workers
    local machineset=$(oc --kubeconfig="${KUBECONFIG}" get machineset -n openshift-machine-api -o name | grep worker | head -1)

    if [ -z "${machineset}" ]; then
        log_error "No worker machineset found"
        return 1
    fi

    # Get current replicas and increase by 1
    local current_replicas=$(oc --kubeconfig="${KUBECONFIG}" get "${machineset}" -n openshift-machine-api -o jsonpath='{.spec.replicas}')
    local new_replicas=$((current_replicas + 1))

    log_info "Scaling machineset ${machineset} from ${current_replicas} to ${new_replicas} replicas"
    oc --kubeconfig="${KUBECONFIG}" scale "${machineset}" -n openshift-machine-api --replicas=${new_replicas}

    log_info "Waiting for new worker node to be ready..."
    local max_wait=1800  # 30 minutes
    local elapsed=0
    local interval=30

    while [ ${elapsed} -lt ${max_wait} ]; do
        local ready_nodes=$(oc --kubeconfig="${KUBECONFIG}" get nodes -l node-role.kubernetes.io/worker --no-headers | grep -c " Ready " || echo "0")

        if [ "${ready_nodes}" -ge "${new_replicas}" ]; then
            log_info "New worker node is ready"
            return 0
        fi

        log_info "Waiting for new worker node (${ready_nodes}/${new_replicas} ready)..."
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    log_error "New worker node did not become ready within ${max_wait} seconds"
    return 1
}

# Get the newest worker node
get_newest_worker_node() {
    oc --kubeconfig="${KUBECONFIG}" get nodes -l node-role.kubernetes.io/worker \
        --sort-by='.metadata.creationTimestamp' \
        -o jsonpath='{.items[-1].metadata.name}'
}

