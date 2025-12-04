#!/usr/bin/env bash

# Container runtime operations

set -uo pipefail

# Check container runtime on a node
check_container_runtime() {
    local node_name="${1:-}"
    local expected_runtime="${2:-runc}"

    if [ -z "${node_name}" ]; then
        log_error "Node name is required"
        return 1
    fi

    log_info "Checking container runtime on node: ${node_name}"

    # Get runtime from CRI-O configuration
    local runtime=$(oc --kubeconfig="${KUBECONFIG}" debug "node/${node_name}" \
        --image=quay.io/openshift/origin-debug:latest \
        -- chroot /host /bin/bash -c "grep -E '^runtime_type' /etc/crio/crio.conf 2>/dev/null | cut -d'=' -f2 | tr -d '\" '" 2>/dev/null)

    # Alternative method: check via crictl if primary method fails
    if [ -z "${runtime}" ]; then
        runtime=$(oc --kubeconfig="${KUBECONFIG}" debug "node/${node_name}" \
            --image=quay.io/openshift/origin-debug:latest \
            -- chroot /host /bin/bash -c "crictl info 2>/dev/null | grep -oP 'runtimeType\":\s*\"\K[^\"]+'" 2>/dev/null)
    fi

    # Default to runc if both methods fail
    if [ -z "${runtime}" ]; then
        runtime="runc"
    fi

    # Get runtime version
    local runtime_version=$(oc --kubeconfig="${KUBECONFIG}" debug "node/${node_name}" \
        --image=quay.io/openshift/origin-debug:latest \
        -- chroot /host /bin/bash -c "runc --version 2>/dev/null | head -1 || crun --version 2>/dev/null | head -1 || echo 'unknown'" 2>/dev/null || echo "unknown")

    log_info "Container runtime on ${node_name}: ${runtime} (${runtime_version})"

    if [ "${runtime}" != "${expected_runtime}" ]; then
        log_error "Expected runtime ${expected_runtime}, but found ${runtime}"
        return 1
    fi

    echo "${runtime}"
    return 0
}

# Change container runtime to crun
change_runtime_to_crun() {
    log_info "Changing container runtime to crun..."

    # Create a MachineConfig to change the runtime
    local mc_name="99-worker-crun"

    oc --kubeconfig="${KUBECONFIG}" apply -f - <<EOF
apiVersion: machineconfiguration.openshift.io/v1
kind: MachineConfig
metadata:
  labels:
    machineconfiguration.openshift.io/role: worker
  name: ${mc_name}
spec:
  config:
    ignition:
      version: 3.2.0
    storage:
      files:
      - contents:
          source: data:text/plain;charset=utf-8;base64,$(echo -e "[crio.runtime]\nruntime_type = \"crun\"" | base64 -w 0)
        mode: 0644
        path: /etc/crio/crio.conf.d/99-crun.conf
        overwrite: true
EOF

    log_info "MachineConfig created. Waiting for nodes to update..."

    # Wait for MachineConfig to be applied
    local max_wait=1800  # 30 minutes
    local elapsed=0
    local interval=30

    while [ ${elapsed} -lt ${max_wait} ]; do
        local updated=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.conditions[?(@.type=="Updated")].status}' 2>/dev/null || echo "False")

        if [ "${updated}" = "True" ]; then
            log_info "MachineConfig applied. Nodes are updating..."
            break
        fi

        log_info "Waiting for MachineConfig to be applied..."
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    # Wait for nodes to be ready
    log_info "Waiting for worker nodes to be ready after runtime change..."
    oc --kubeconfig="${KUBECONFIG}" wait --for=condition=Ready nodes -l node-role.kubernetes.io/worker --timeout=1800s || {
        log_error "Worker nodes did not become ready after runtime change"
        return 1
    }

    log_info "Container runtime changed to crun"
}

