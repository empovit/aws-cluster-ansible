#!/usr/bin/env bash

# GPU workload management

set -uo pipefail

# Deploy and verify gpu-burn
deploy_gpu_burn() {
    local pod_name="${1:-gpu-burn}"
    local node_selector="${2:-}"
    local duration="${3:-${GPU_BURN_DURATION}}"  # Use provided duration or default from config

    # Validate pod name (must be valid Kubernetes resource name: DNS subdomain)
    if ! [[ "${pod_name}" =~ ^[a-z0-9]([-a-z0-9]*[a-z0-9])?(\.[a-z0-9]([-a-z0-9]*[a-z0-9])?)*$ ]]; then
        log_error "Invalid pod name '${pod_name}'. Must be a valid DNS subdomain (lowercase alphanumeric, '-', '.')"
        return 1
    fi

    # Validate node selector if provided (must be valid hostname)
    if [ -n "${node_selector}" ] && ! [[ "${node_selector}" =~ ^[a-z0-9]([-a-z0-9]*[a-z0-9])?(\.[a-z0-9]([-a-z0-9]*[a-z0-9])?)*$ ]]; then
        log_error "Invalid node selector '${node_selector}'. Must be a valid DNS subdomain"
        return 1
    fi

    log_info "Deploying gpu-burn pod: ${pod_name} (duration: ${duration}s)"

    # Create a temporary file with the gpu-burn YAML
    local temp_file=$(mktemp)
    cp "${RESOURCES_DIR}/gpu-burn.yaml" "${temp_file}"

    # Modify pod name if needed (only the Pod metadata, not namespace or container name)
    if [ "${pod_name}" != "gpu-burn" ]; then
        log_info "Setting pod name to ${pod_name}"
        if ! sed -i "/^kind: Pod$/,/^spec:$/ s/^  name: gpu-burn$/  name: ${pod_name}/" "${temp_file}"; then
            log_error "Failed to modify pod name in YAML"
            rm -f "${temp_file}"
            return 1
        fi

        # Verify the pod name was actually changed
        if ! grep -q "^  name: ${pod_name}$" "${temp_file}"; then
            log_error "Pod name replacement failed - sed pattern didn't match"
            log_error "Expected to find pod name: ${pod_name}"
            rm -f "${temp_file}"
            return 1
        fi
    fi

    # Modify gpu-burn duration
    log_info "Setting gpu-burn duration to ${duration}s"
    if ! sed -i "s/\(args: \[.*\)\"\([0-9]\+\)\"\]/\1\"${duration}\"]/" "${temp_file}"; then
        log_error "Failed to modify gpu-burn duration in YAML"
        rm -f "${temp_file}"
        return 1
    fi

    # Verify the duration was actually changed
    if ! grep -q "args: \[.*\"${duration}\"\]" "${temp_file}"; then
        log_error "Duration replacement failed - sed pattern didn't match"
        log_error "Expected to find duration: ${duration}"
        log_error "YAML content:"
        grep "args:" "${temp_file}" || true
        rm -f "${temp_file}"
        return 1
    fi

    # Add node selector if provided
    if [ -n "${node_selector}" ]; then
        # Add nodeSelector to the pod spec using yq or sed
        if command -v yq &> /dev/null; then
            yq eval ".spec.nodeSelector = {\"kubernetes.io/hostname\": \"${node_selector}\"}" -i "${temp_file}"
        else
            # Fallback: use sed to add nodeSelector before containers
            sed -i "/spec:/a\\
  nodeSelector:\\
    kubernetes.io/hostname: ${node_selector}" "${temp_file}"
        fi
    fi

    oc --kubeconfig="${KUBECONFIG}" apply -f "${temp_file}" || {
        log_error "Failed to apply gpu-burn manifest"
        rm -f "${temp_file}"
        return 1
    }
    rm -f "${temp_file}"

    log_info "Waiting for gpu-burn pod to be running..."
    oc --kubeconfig="${KUBECONFIG}" wait --for=condition=Ready pod/${pod_name} -n gpu-burn --timeout=300s || {
        log_error "gpu-burn pod did not become ready"
        oc --kubeconfig="${KUBECONFIG}" describe pod/${pod_name} -n gpu-burn
        oc --kubeconfig="${KUBECONFIG}" logs pod/${pod_name} -n gpu-burn || true
        return 1
    }

    log_info "Verifying gpu-burn is running successfully..."
    sleep 10

    # Check pod status
    local phase=$(oc --kubeconfig="${KUBECONFIG}" get pod/${pod_name} -n gpu-burn -o jsonpath='{.status.phase}')
    if [ "${phase}" != "Running" ]; then
        log_error "gpu-burn pod is not running. Phase: ${phase}"
        oc --kubeconfig="${KUBECONFIG}" describe pod/${pod_name} -n gpu-burn
        oc --kubeconfig="${KUBECONFIG}" logs pod/${pod_name} -n gpu-burn || true
        return 1
    fi

    # Check logs for any errors
    log_info "Checking gpu-burn logs..."
    oc --kubeconfig="${KUBECONFIG}" logs pod/${pod_name} -n gpu-burn --tail=20 || true

    log_info "gpu-burn pod is running successfully (will run for ${duration}s)"
}

# Delete gpu-burn pod
delete_gpu_burn() {
    local pod_name="${1:-gpu-burn}"
    log_info "Deleting gpu-burn pod: ${pod_name}"
    oc --kubeconfig="${KUBECONFIG}" delete pod/${pod_name} -n gpu-burn --ignore-not-found=true
    log_info "gpu-burn pod deleted"
}

