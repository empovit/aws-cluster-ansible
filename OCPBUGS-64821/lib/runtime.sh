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

    # Check actual CRI-O configuration files (not the merged output with commented defaults)
    # Check specific config files in reverse order (later files override earlier ones)
    local runtime_output
    runtime_output=$(timeout 120 oc --kubeconfig="${KUBECONFIG}" debug "node/${node_name}" \
        -- chroot /host /bin/bash -c \
        "for f in /etc/crio/crio.conf /etc/crio/crio.conf.d/00-default /etc/crio/crio.conf.d/01-ctrcfg-defaultRuntime; do [ -f \$f ] && cat \$f; done 2>/dev/null | grep 'default_runtime' | grep -v '^[[:space:]]*#' | grep -v 'name of' | grep -v 'inherit' | tail -1 | sed 's/.*=[[:space:]]*\"\([^\"]*\)\".*/\1/'" \
        2>&1)

    local debug_exit=$?
    if [ ${debug_exit} -eq 124 ]; then
        log_error "Timeout while checking container runtime on node ${node_name}"
        return 1
    fi

    # Extract the runtime value from debug output (filter out debug pod messages)
    local runtime=$(echo "${runtime_output}" | grep -v "Starting pod" | grep -v "Removing debug pod" | grep -v "To use host" | grep -v "^$" | grep -E "^(runc|crun)$" | head -1 | tr -d '\n\r' | xargs)

    # If not explicitly configured, query crio config for the effective default
    if [ -z "${runtime}" ]; then
        log_info "No explicit runtime config found, checking crio effective configuration..."
        runtime_output=$(timeout 120 oc --kubeconfig="${KUBECONFIG}" debug "node/${node_name}" \
            -- chroot /host /bin/bash -c \
            "crio config 2>/dev/null | grep -E '^[[:space:]]*(#[[:space:]]*)?default_runtime[[:space:]]*=' | grep -v 'name of' | grep -v 'inherit' | tail -1 | sed 's/.*=[[:space:]]*\"\([^\"]*\)\".*/\1/'" \
            2>&1)

        runtime=$(echo "${runtime_output}" | grep -v "Starting pod" | grep -v "Removing debug pod" | grep -v "To use host" | grep -v "^$" | grep -E "^(runc|crun)$" | head -1 | tr -d '\n\r' | xargs)
    fi

    if [ -z "${runtime}" ]; then
        log_error "Could not determine container runtime from crio config on ${node_name}"
        return 1
    fi

    log_info "Container runtime on ${node_name}: ${runtime}"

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

    # Check if the override MachineConfig exists (created during upgrade from older version)
    local override_mc="00-override-worker-generated-crio-default-container-runtime"

    if oc --kubeconfig="${KUBECONFIG}" get machineconfig "${override_mc}" &>/dev/null; then
        log_info "Found ${override_mc} (carries runc from older version)"
        log_info "Deleting ${override_mc} to allow cluster default runtime (crun)..."

        oc --kubeconfig="${KUBECONFIG}" delete machineconfig "${override_mc}" || {
            log_error "Failed to delete ${override_mc}"
            return 1
        }

        log_info "Override MachineConfig deleted. Nodes will update to use crun..."
    else
        log_info "No override MachineConfig found. Creating explicit crun configuration..."

        # Fallback: Create a MachineConfig to explicitly set crun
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
          source: data:text/plain;charset=utf-8;base64,$(echo -e "[crio.runtime]\ndefault_runtime = \"crun\"" | base64 -w 0)
        mode: 0644
        path: /etc/crio/crio.conf.d/99-crun.conf
        overwrite: true
EOF
        log_info "MachineConfig created"
    fi

    log_info "Waiting for MachineConfigPool to start updating..."

    # Wait for MachineConfigPool to start updating (Updating=True)
    local max_wait=300  # 5 minutes
    local elapsed=0
    local interval=10

    while [ ${elapsed} -lt ${max_wait} ]; do
        local updating=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.conditions[?(@.type=="Updating")].status}' 2>/dev/null || echo "False")

        if [ "${updating}" = "True" ]; then
            log_info "MachineConfigPool is now updating. Nodes will reboot..."
            break
        fi

        log_info "Waiting for MachineConfigPool to start updating..."
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    # Verify that the MachineConfigPool actually started updating
    local updating=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.conditions[?(@.type=="Updating")].status}' 2>/dev/null || echo "False")
    if [ "${updating}" != "True" ]; then
        log_error "MachineConfigPool did not start updating within ${max_wait} seconds"
        log_error "Check MachineConfigPool status: oc get machineconfigpool worker -o yaml"
        return 1
    fi

    # Now wait for the MachineConfigPool to finish updating
    log_info "Waiting for MachineConfigPool to finish updating (nodes rebooting)..."
    max_wait=1800  # 30 minutes
    elapsed=0
    interval=30

    while [ ${elapsed} -lt ${max_wait} ]; do
        local updated=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.conditions[?(@.type=="Updated")].status}' 2>/dev/null || echo "False")
        local updating=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.conditions[?(@.type=="Updating")].status}' 2>/dev/null || echo "True")
        local degraded=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.conditions[?(@.type=="Degraded")].status}' 2>/dev/null || echo "False")

        if [ "${updated}" = "True" ] && [ "${updating}" = "False" ] && [ "${degraded}" = "False" ]; then
            log_info "MachineConfigPool update complete. All nodes have been updated."
            break
        fi

        local ready=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.readyMachineCount}' 2>/dev/null || echo "0")
        local desired=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.machineCount}' 2>/dev/null || echo "0")
        local updated_count=$(oc --kubeconfig="${KUBECONFIG}" get machineconfigpool worker -o jsonpath='{.status.updatedMachineCount}' 2>/dev/null || echo "0")

        log_info "MachineConfigPool status: Updated=${updated}, Updating=${updating}, Degraded=${degraded}, Ready=${ready}/${desired}, UpdatedMachines=${updated_count}/${desired}"
        sleep ${interval}
        elapsed=$((elapsed + interval))
    done

    if [ ${elapsed} -ge ${max_wait} ]; then
        log_error "Timeout waiting for MachineConfigPool to finish updating"
        return 1
    fi

    # Final check: wait for nodes to be ready
    log_info "Waiting for worker nodes to be ready..."
    oc --kubeconfig="${KUBECONFIG}" wait --for=condition=Ready nodes -l node-role.kubernetes.io/worker --timeout=300s || {
        log_error "Worker nodes did not become ready after runtime change"
        return 1
    }

    log_info "Container runtime changed to crun"
}

