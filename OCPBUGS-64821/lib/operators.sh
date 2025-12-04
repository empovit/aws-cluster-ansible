#!/usr/bin/env bash

# Operator installation and management: NFD and GPU operators

set -uo pipefail

# Install NFD operator
install_nfd_operator() {
    log_info "Installing NFD operator..."

    oc --kubeconfig="${KUBECONFIG}" apply -f "${RESOURCES_DIR}/nfd-operator-resources.yaml" || {
        log_error "Failed to apply NFD operator resources"
        return 1
    }

    sleep 15

    log_info "Waiting for NFD CSV..."
    local csv_name=""
    local max_wait=120
    local elapsed=0

    while [ ${elapsed} -lt ${max_wait} ]; do
        csv_name=$(oc --kubeconfig="${KUBECONFIG}" get csv -n openshift-nfd -o name 2>/dev/null | head -1)
        if [ -n "${csv_name}" ]; then
            log_info "Found CSV: ${csv_name}"
            break
        fi
        sleep 10
        elapsed=$((elapsed + 10))
    done

    if [ -z "${csv_name}" ]; then
        log_error "NFD CSV not found after ${max_wait}s"
        return 1
    fi

    log_info "Waiting for NFD CSV to be ready..."
    oc --kubeconfig="${KUBECONFIG}" wait --for=jsonpath='{.status.reason}'=InstallSucceeded --timeout=360s -n openshift-nfd "${csv_name}" || {
        log_error "NFD operator installation failed"
        return 1
    }

    log_info "Waiting for NFD deployment..."
    timeout 60s bash -c "until oc --kubeconfig=\"${KUBECONFIG}\" get deployment nfd-controller-manager -n openshift-nfd -o name &>/dev/null; do sleep 10; done" || {
        log_error "NFD deployment not found"
        return 1
    }

    oc --kubeconfig="${KUBECONFIG}" rollout status deployment nfd-controller-manager -n openshift-nfd || {
        log_error "NFD deployment rollout failed"
        return 1
    }

    log_info "Creating NFD instance..."
    local nfd_instance=$(oc --kubeconfig="${KUBECONFIG}" get "${csv_name}" -n openshift-nfd -o jsonpath='{.metadata.annotations.alm-examples}' | jq -r 'map(select(.kind == "NodeFeatureDiscovery")) | .[0]')
    echo "${nfd_instance}" | oc --kubeconfig="${KUBECONFIG}" apply -f - || {
        log_error "Failed to create NFD instance"
        return 1
    }

    log_info "NFD operator installed successfully"
}

# Install GPU operator with CDI disabled
install_gpu_operator() {
    log_info "Installing GPU operator with CDI disabled..."

    oc --kubeconfig="${KUBECONFIG}" apply -f "${RESOURCES_DIR}/gpu-operator-resources.yaml" || {
        log_error "Failed to apply GPU operator resources"
        return 1
    }

    sleep 15

    log_info "Waiting for GPU operator CSV..."
    local csv_name=""
    local max_wait=120
    local elapsed=0

    while [ ${elapsed} -lt ${max_wait} ]; do
        csv_name=$(oc --kubeconfig="${KUBECONFIG}" get csv -n nvidia-gpu-operator -o name 2>/dev/null | head -1)
        if [ -n "${csv_name}" ]; then
            log_info "Found CSV: ${csv_name}"
            break
        fi
        sleep 10
        elapsed=$((elapsed + 10))
    done

    if [ -z "${csv_name}" ]; then
        log_error "GPU operator CSV not found after ${max_wait}s"
        return 1
    fi

    log_info "Waiting for GPU operator CSV to be ready..."
    oc --kubeconfig="${KUBECONFIG}" wait --for=jsonpath='{.status.reason}'=InstallSucceeded --timeout=360s -n nvidia-gpu-operator "${csv_name}" || {
        log_error "GPU operator installation failed"
        return 1
    }

    log_info "Waiting for GPU operator deployment..."
    timeout 60s bash -c "until oc --kubeconfig=\"${KUBECONFIG}\" get deployment gpu-operator -n nvidia-gpu-operator -o name &>/dev/null; do sleep 10; done" || {
        log_error "GPU operator deployment not found"
        return 1
    }

    oc --kubeconfig="${KUBECONFIG}" rollout status deployment gpu-operator -n nvidia-gpu-operator || {
        log_error "GPU operator deployment rollout failed"
        return 1
    }

    log_info "Creating ClusterPolicy with CDI disabled..."
    local cluster_policy=$(oc --kubeconfig="${KUBECONFIG}" get "${csv_name}" -n nvidia-gpu-operator -o jsonpath='{.metadata.annotations.alm-examples}' | jq -r 'map(select(.kind == "ClusterPolicy")) | .[0]')

    # Modify ClusterPolicy to disable CDI
    cluster_policy=$(echo "${cluster_policy}" | jq '.spec.cdi.enabled = false')

    echo "${cluster_policy}" | oc --kubeconfig="${KUBECONFIG}" apply -f - || {
        log_error "Failed to create ClusterPolicy"
        return 1
    }

    log_info "GPU operator installed with CDI disabled"
}

# Wait for ClusterPolicy to be ready
wait_for_cluster_policy_ready() {
    log_info "Waiting for ClusterPolicy to be ready..."

    local max_wait=1800  # 30 minutes
    local elapsed=0
    local interval=30

    while [ ${elapsed} -lt ${max_wait} ]; do
        local status=$(oc --kubeconfig="${KUBECONFIG}" get clusterpolicy -n nvidia-gpu-operator -o jsonpath='{.items[0].status.state}' 2>/dev/null || echo "")

        if [ "${status}" = "ready" ]; then
            log_info "ClusterPolicy is ready"
            return 0
        fi

        log_info "ClusterPolicy status: ${status:-unknown}, waiting..."
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    log_error "ClusterPolicy did not become ready within ${max_wait} seconds"
    return 1
}

