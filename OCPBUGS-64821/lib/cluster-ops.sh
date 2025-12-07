#!/usr/bin/env bash

# Cluster operations: access, version, upgrade, scaling

set -uo pipefail

# Check if upgrade path exists in Cincinnati (direct or conditional)
_check_upgrade_edge() {
    local graph="$1"
    local from_version="$2"
    local to_version="$3"

    # Check direct edges
    local from_idx=$(echo "$graph" | jq -r --arg v "$from_version" '[.nodes[].version] | index($v)')
    local to_idx=$(echo "$graph" | jq -r --arg v "$to_version" '[.nodes[].version] | index($v)')

    if [ -n "$from_idx" ] && [ -n "$to_idx" ]; then
        local has_direct=$(echo "$graph" | jq -r --argjson f "$from_idx" --argjson t "$to_idx" \
            '[.edges[] | select(.[0] == $f and .[1] == $t)] | length > 0')

        if [ "$has_direct" = "true" ]; then
            echo "direct"
            return 0
        fi
    fi

    # Check conditional edges
    local has_conditional=$(echo "$graph" | jq -r --arg f "$from_version" --arg t "$to_version" \
        '[.conditionalEdges[]? | select(.edges[]? | select(.from == $f and .to == $t))] | length > 0')

    if [ "$has_conditional" = "true" ]; then
        echo "conditional"
        return 0
    fi

    echo "none"
    return 1
}

# Show risks for conditional upgrade path
_show_upgrade_risks() {
    local graph="$1"
    local from_version="$2"
    local to_version="$3"

    log_warn "⚠ This upgrade path has associated risks/warnings:"
    echo "$graph" | jq -r --arg f "$from_version" --arg t "$to_version" \
        '.conditionalEdges[] | select(.edges[] | select(.from == $f and .to == $t)) |
         .risks[] | "  - \(.name): \(.message)"'
}

# Show available upgrade paths
_show_available_paths() {
    local graph="$1"
    local from_version="$2"

    log_info "Available upgrade targets from ${from_version}:"

    # Get node index
    local from_idx=$(echo "$graph" | jq -r --arg v "$from_version" '[.nodes[].version] | index($v)')

    # Show direct edges
    if [ -n "$from_idx" ]; then
        echo "$graph" | jq -r --argjson f "$from_idx" \
            '.nodes as $n | .edges | map(select(.[0] == $f)) | .[] | "  → \($n[.[1]].version) (direct)"' | head -10
    fi

    # Show conditional edges
    echo "$graph" | jq -r --arg f "$from_version" \
        '.conditionalEdges[]? | .edges[]? | select(.from == $f) | "  → \(.to) (conditional)"' | head -10
}

# Pre-flight validation: verify versions exist and check upgrade path
validate_upgrade_path() {
    local from_version="$1"
    local to_version="$2"

    log_info "Pre-flight validation: ${from_version} -> ${to_version}"

    # Verify both versions exist
    log_info "Checking if ${from_version} exists..."
    if ! oc adm release info "$from_version" &>/dev/null; then
        log_error "✗ Source version ${from_version} not found"
        return 1
    fi
    log_info "✓ Source version exists: ${from_version}"

    log_info "Checking if ${to_version} exists..."
    if ! oc adm release info "$to_version" &>/dev/null; then
        log_error "✗ Target version ${to_version} not found"
        return 1
    fi
    log_info "✓ Target version exists: ${to_version}"

    # Query Cincinnati for upgrade graph
    local to_channel="stable-$(echo $to_version | cut -d. -f1-2)"
    log_info "Validating upgrade path in Cincinnati (channel: ${to_channel})..."

    local graph=$(curl -sL "https://api.openshift.com/api/upgrades_info/v1/graph?channel=${to_channel}&arch=amd64" 2>/dev/null)

    if [ -z "$graph" ] || ! echo "$graph" | jq -e '.nodes' &>/dev/null; then
        log_error "✗ Could not query Cincinnati API"
        return 1
    fi

    # Check if versions are in the channel
    local from_in_channel=$(echo "$graph" | jq -r --arg v "$from_version" '[.nodes[].version] | index($v)')
    local to_in_channel=$(echo "$graph" | jq -r --arg v "$to_version" '[.nodes[].version] | index($v)')

    if [ -z "$from_in_channel" ]; then
        log_error "✗ Source version ${from_version} not found in ${to_channel} channel"
        return 1
    fi

    if [ -z "$to_in_channel" ]; then
        log_error "✗ Target version ${to_version} not found in ${to_channel} channel"
        return 1
    fi

    # Check for upgrade path (direct or conditional)
    local edge_type=$(_check_upgrade_edge "$graph" "$from_version" "$to_version")

    case "$edge_type" in
        direct)
            log_info "✓ Direct upgrade path confirmed"
            log_info "✓ Pre-flight validation complete"
            return 0
            ;;
        conditional)
            log_info "✓ Conditional upgrade path found (with known issues)"
            _show_upgrade_risks "$graph" "$from_version" "$to_version"
            log_info "✓ Pre-flight validation complete"
            return 0
            ;;
        none)
            log_error "✗ No upgrade path found from ${from_version} to ${to_version}"
            echo ""
            _show_available_paths "$graph" "$from_version"
            echo ""
            log_error "Please choose one of the available versions above"
            return 1
            ;;
    esac
}

# Get release image for a specific OpenShift version
get_release_image() {
    local version="${1}"
    log_info "Getting release image for OpenShift ${version}..."

    # Use oc adm release info to get the release image
    local release_image=$(oc adm release info "${version}" --output=json 2>/dev/null | jq -r '.image' 2>/dev/null)

    if [ -z "${release_image}" ]; then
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

    # Extract major.minor version for channel switching
    local target_channel="stable-$(echo ${target_version} | cut -d. -f1-2)"
    local current_channel=$(oc --kubeconfig="${KUBECONFIG}" get clusterversion version -o jsonpath='{.spec.channel}' 2>/dev/null || echo "")

    # Switch channel if needed
    if [ "${current_channel}" != "${target_channel}" ]; then
        log_info "Switching from channel ${current_channel} to ${target_channel}..."
        oc --kubeconfig="${KUBECONFIG}" adm upgrade channel "${target_channel}" || {
            log_error "Failed to switch upgrade channel"
            return 1
        }
    fi

    # Try to upgrade to specific version
    log_info "Starting cluster upgrade..."
    local upgrade_cmd="oc --kubeconfig=\"${KUBECONFIG}\" adm upgrade --to=\"${target_version}\""
    
    # Add --allow-not-recommended flag if configured
    if [ "${ALLOW_NOT_RECOMMENDED:-true}" = "true" ]; then
        log_info "Allowing not-recommended upgrades (ALLOW_NOT_RECOMMENDED=true)"
        upgrade_cmd="${upgrade_cmd} --allow-not-recommended"
    fi
    
    eval "${upgrade_cmd}" || {
        log_error "Failed to initiate cluster upgrade to ${target_version}"
        log_error "The version may not be available in channel ${target_channel}"
        log_info "Available updates:"
        oc --kubeconfig="${KUBECONFIG}" adm upgrade
        return 1
    }

    log_info "Waiting for cluster upgrade to complete..."
    # Wait for upgrade to complete
    local max_wait=5400  # 90 minutes (conditional upgrades may take longer)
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
    oc --kubeconfig="${KUBECONFIG}" scale "${machineset}" -n openshift-machine-api --replicas=${new_replicas} || {
        log_error "Failed to scale machineset ${machineset}"
        return 1
    }

    log_info "Waiting for new worker node to be ready..."
    local max_wait=1800  # 30 minutes
    local elapsed=0
    local interval=30

    while [ ${elapsed} -lt ${max_wait} ]; do
        local ready_nodes=$(oc --kubeconfig="${KUBECONFIG}" get nodes -l node-role.kubernetes.io/worker --no-headers | grep -c " Ready " || echo "0")

        if [ "${ready_nodes}" -ge "${new_replicas}" ]; then
            log_info "New worker node is ready"
            break
        fi

        log_info "Waiting for new worker node (${ready_nodes}/${new_replicas} ready)..."
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    if [ ${elapsed} -ge ${max_wait} ]; then
        log_error "New worker node did not become ready within ${max_wait} seconds"
        return 1
    fi

    # Wait for GPU operator to be ready on all nodes (including the new one)
    log_info "Waiting for GPU operator to be ready on all nodes (including new node)..."
    local new_node=$(get_newest_worker_node)
    log_info "New node: ${new_node}"

    # Reuse the wait_for_cluster_policy_ready function from operators.sh
    # This will ensure all GPU operator components are ready cluster-wide
    if ! wait_for_cluster_policy_ready; then
        log_error "GPU operator did not become ready on all nodes"
        return 1
    fi

    log_info "GPU operator is ready on all worker nodes including ${new_node}"
    return 0
}

# Get the newest worker node
get_newest_worker_node() {
    oc --kubeconfig="${KUBECONFIG}" get nodes -l node-role.kubernetes.io/worker \
        --sort-by='.metadata.creationTimestamp' \
        -o jsonpath='{.items[-1].metadata.name}'
}

