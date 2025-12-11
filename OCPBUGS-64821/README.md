# OCPBUGS-64821 Test Automation

This directory contains automation for testing container runtime compatibility with NVIDIA GPU operator across OpenShift upgrades and runtime changes.

## Overview

This test scenario validates that:
1. GPU workloads function correctly with both `runc` and `crun` container runtimes
2. GPU operator remains functional after OpenShift cluster upgrades
3. GPU operator configuration (CDI disabled) persists across upgrades
4. New worker nodes inherit the correct container runtime configuration
5. GPU workloads can be scheduled and run successfully on newly added nodes

## Prerequisites

1. **OpenShift CLI (`oc`)**: Required for cluster operations
   - Install from: https://mirror.openshift.com/pub/openshift-v4/clients/ocp/
   - Must be available in system PATH

2. **OpenShift Installer (`openshift-install`)**: For cluster creation
   - Version-specific installers are automatically downloaded as needed
   - Downloads are managed by `installers/download-installer.sh`
   - No manual installation required

3. **Ansible**: For running the cluster creation playbook
   - Install: `pip install ansible`

4. **jq**: For JSON parsing
   - Install: `dnf install jq` or `apt install jq`

5. **AWS Credentials**: Configured in `sensitive-vars.yml`

6. **Pull Secret**: Updated for `registry.ci.openshift.org` (for nightly builds)

## How It Works

The automation uses version-specific installer binaries to ensure compatibility:

1. **Version Check**: Checks if installer for the target version exists in `installers/` directory
   ```bash
   installers/openshift-install-4.17.0
   ```

2. **Auto-Download**: If installer not found, automatically downloads it
   ```bash
   ./installers/download-installer.sh 4.17.0
   ```

3. **Installation**: Uses the version-specific installer to create the cluster
   ```bash
   ./installers/openshift-install-4.17.0 create cluster
   ```

4. **Version Verification**: After installation/upgrade, verifies the cluster is running the expected version
   ```bash
   oc get clusterversion version -o jsonpath='{.status.desired.version}'
   ```

This approach ensures the installer matches the target OpenShift version.

## Usage

### Basic Usage

Run all steps from the beginning:
```bash
cd OCPBUGS-64821
./run-test.sh
```

The test will automatically perform pre-flight validation before starting:
- Verifies that both the initial and upgrade versions exist
- Checks Cincinnati upgrade graph for **both direct and conditional** upgrade paths
- Conditional paths may have associated risks/warnings (e.g., known issues)
- **Fails immediately** if no upgrade path exists - preventing wasted time on unupgradeable clusters
- This validation happens BEFORE cluster installation to catch issues early

### Custom Initial Version

Set a specific initial OpenShift version (default is 4.17.39):
```bash
INITIAL_VERSION=4.17.44 ./run-test.sh
```

### Resume from a Specific Step

If a step fails, you can resume from that step after debugging:
```bash
./run-test.sh --resume-from 5
# or
./run-test.sh --start-from 5
```

## Test Steps

### Step 1: Install OpenShift Cluster

**Approach**:
- Check if version-specific installer exists (e.g., `openshift-install-4.17.39`)
- If not found, automatically download it using `download-installer.sh`
- Run Ansible playbook `create-cluster.yml` with the version-specific installer
- Create HA cluster with 3 control plane nodes and 1 GPU worker node (`g4dn.xlarge`)
- Verify the installed cluster version matches the requested version

**Key Configuration**:
```yaml
cluster_type: ha
worker_count: 1
machine_type: g4dn.xlarge
aws_region: us-east-1
```

**Version Verification**:
- Ansible playbook verifies the installed version immediately after cluster creation
- Step script also verifies version using `verify_cluster_version()` function
- Fails if version mismatch is detected

### Step 2: Verify Container Runtime
**Approach**: Check the CRI-O configuration on worker nodes to confirm the default container runtime is `runc`:
- Use `check_container_runtime()` function which:
  - Accesses the node via `oc debug` (with 120-second timeout)
  - Inspects actual CRI-O configuration files in `/etc/crio/crio.conf.d/`
  - Checks for `default_runtime` setting in config files (in order: `/etc/crio/crio.conf`, `00-default`, `01-ctrcfg-defaultRuntime`)
  - Falls back to checking `crio config` output if not explicitly configured
  - Filters out debug pod messages to extract the actual runtime value
- The expected runtime at this stage is `runc`, which is the default in OpenShift 4.17.x versions

### Step 3: Install NFD Operator
**Approach**: Install the Node Feature Discovery (NFD) operator using OLM:
- Apply operator resources (Namespace, OperatorGroup, Subscription)
- Wait for the CSV to be installed and in `InstallSucceeded` state
- Wait for the NFD controller manager deployment to be ready
- Create a NodeFeatureDiscovery instance from the CSV's alm-examples annotation

NFD is required for GPU operator to discover GPU-capable nodes.

### Step 4: Install GPU Operator with CDI Disabled
**Approach**: Install the NVIDIA GPU operator with Container Device Interface (CDI) explicitly disabled:
- Apply GPU operator resources (Namespace, OperatorGroup, Subscription)
- Wait for the CSV to be installed
- Wait for the GPU operator deployment to be ready
- Extract the ClusterPolicy from the CSV's alm-examples annotation
- Modify the ClusterPolicy to set `spec.cdi.enabled = false`
- Apply the modified ClusterPolicy

This ensures CDI is disabled from the start, which is a key requirement for this test.

### Step 5: Verify ClusterPolicy is Ready
**Approach**: Monitor the ClusterPolicy status until it reaches the `ready` state:
- Poll the ClusterPolicy status using `oc get clusterpolicy`
- Wait for the status to be `ready`, indicating all GPU operator components are deployed and functional
- Set a reasonable timeout (e.g., 30 minutes) to account for driver installation and node configuration

### Step 6: Deploy and Verify gpu-burn
**Approach**: Deploy a GPU workload to validate GPU functionality:
- Create a temporary copy of the gpu-burn YAML from resources
- Modify the duration to match `GPU_BURN_DURATION` (default: 60 seconds)
- Apply the gpu-burn pod manifest which requests 1 GPU resource
- **Error handling**: If `oc apply` fails, cleanup temp file and return error immediately
- Wait for the pod to reach `Ready` state (5 minute timeout)
- Verify the pod is in Running phase
- Check logs for any errors (displays last 20 lines)
- The default 60-second duration is sufficient to validate GPU functionality without long waits

### Step 7: Delete gpu-burn Pod
**Approach**: Clean up the test pod before proceeding to the upgrade phase:
- Delete the gpu-burn pod using `oc delete pod`
- This prepares the cluster for the upgrade process

### Step 8: Upgrade Cluster to Target Version
**Approach**: Perform a minor version upgrade of the OpenShift cluster:
- Use `oc adm upgrade` to initiate the upgrade to the target version (default: 4.18.28, configurable via `UPGRADE_VERSION`)
- Monitor the ClusterVersion resource to track upgrade progress
- Wait for the upgrade to complete (status shows Completed in history)
- The upgrade process includes node updates and may take 30-60 minutes
- **Verify the upgraded cluster version matches the expected version**

**Version Verification**:
- After upgrade completes, verifies cluster is on the expected version
- Fails if version mismatch is detected

**Note**: Different upgrade paths may be direct or conditional (with known issues/warnings). Pre-flight validation checks both types of upgrade edges in Cincinnati to ensure the path is supported before installation begins.

### Step 9: Apply Custom RHCOS Image (Optional)
**Approach**: Apply a custom RHCOS image if provided via `CUSTOM_RHCOS_IMAGE` environment variable:
- If `CUSTOM_RHCOS_IMAGE` is set, create and apply a MachineConfig with the custom image
- Waits for the MachineConfig to be processed by the Machine Config Operator (MCO)
- If `CUSTOM_RHCOS_IMAGE` is not set, the step is skipped

### Step 10: Verify Runtime is Still runc
**Approach**: After upgrade, confirm the container runtime remains `runc`:
- Use the same method as Step 2 to check the runtime on worker nodes
- Verify that the upgrade did not change the default runtime configuration
- This validates that runtime settings persist across upgrades

### Step 11: Verify GPU Operator Health and CDI Status
**Approach**: Ensure GPU operator remains functional after upgrade:
- Check that ClusterPolicy is in `ready` state
- Verify that `spec.cdi.enabled` is still `false` in the ClusterPolicy
- This confirms that operator configuration persists through upgrades

### Step 12: Deploy and Verify gpu-burn After Upgrade
**Approach**: Validate GPU workloads still function after the upgrade:
- Deploy gpu-burn again using the same YAML
- Verify the pod runs successfully
- This confirms GPU functionality is maintained across cluster upgrades

### Step 13: Delete gpu-burn Pod
**Approach**: Clean up before changing the container runtime:
- Delete the gpu-burn pod to prepare for runtime change

### Step 14: Change Container Runtime to crun
**Approach**: Switch from `runc` to `crun` by removing the upgrade-generated override:
- Check if the `00-override-worker-generated-crio-default-container-runtime` MachineConfig exists
  - This MachineConfig is automatically created during upgrades from versions with `runc` to preserve the old runtime
  - It writes to `/etc/crio/crio.conf.d/01-ctrcfg-defaultRuntime` to override the default
- If the override exists:
  - Delete the MachineConfig to allow the cluster to use its default runtime (`crun` in 4.18.28)
  - The removal triggers a MachineConfigPool update and node reconfiguration
- If the override doesn't exist:
  - Create a `99-worker-crun` MachineConfig to explicitly set `default_runtime = "crun"`
  - This writes to `/etc/crio/crio.conf.d/99-crun.conf`
- Wait for the MachineConfigPool to start updating (Updating=True)
- Wait for the MachineConfigPool to finish updating (Updated=True, Updating=False, Degraded=False)
- Wait for all worker nodes to be Ready
- This approach handles both upgrade scenarios and fresh installs

### Step 15: Verify Runtime is crun
**Approach**: Confirm the runtime change was successful:
- Check the CRI-O configuration on worker nodes
- Verify `crun` is now the active runtime
- This validates the runtime change was applied correctly

### Step 16: Deploy and Verify gpu-burn with crun
**Approach**: Test GPU workloads with the new runtime:
- Deploy gpu-burn again
- Verify it runs successfully with `crun`
- This validates GPU operator compatibility with `crun` runtime

### Step 17: Scale Out Cluster
**Approach**: Add an additional GPU worker node to the cluster:
- Identify the worker MachineSet
- Scale the MachineSet from 1 to 2 replicas using `oc scale`
- Wait for the new machine to be provisioned and the node to join the cluster
- Wait for the node to become Ready
- **Wait for GPU operator to be ready on all nodes** (reuses `wait_for_cluster_policy_ready()`)
  - This ensures the GPU operator ClusterPolicy reaches "ready" state
  - Confirms all GPU operator components are deployed on the new node
  - Critical for ensuring the node is fully configured before running workloads
- This validates that runtime configuration and GPU operator automatically apply to new nodes

### Step 18: Verify Runtime on New Node
**Approach**: Check the container runtime on the newly added worker node:
- Get the newest worker node using `get_newest_worker_node()` (sorts by creation timestamp)
- Use `check_container_runtime()` to verify the runtime is `crun`
  - This function uses `oc debug` to access the node
  - Checks actual CRI-O configuration files for the `default_runtime` setting
  - Validates the runtime matches expectations
- This confirms new nodes inherit the cluster's runtime configuration
- **Note**: Runtime version check was removed to avoid multiple debug sessions and potential hangs

### Step 19: Deploy gpu-burn on New Node
**Approach**: Validate GPU functionality on the new worker:
- Get the newest worker node using `get_newest_worker_node()`
- Deploy a second instance of gpu-burn with name `gpu-burn-2`
- Use `nodeSelector` with `kubernetes.io/hostname` to ensure it schedules on the specific new node
- Wait for the pod to be Ready (5 minute timeout)
- Verify the pod reaches Running state
- Check logs for any errors
- This confirms GPU operator and workloads function correctly on newly scaled nodes with `crun`

## File Structure

```
OCPBUGS-64821/
├── run-test.sh           # Main orchestrator script
├── lib/
│   ├── common.sh         # Entry point that sources all modules
│   ├── config.sh         # Configuration variables
│   ├── utils.sh          # Logging and error handling
│   ├── cluster-ops.sh    # Cluster operations (upgrade, scale, version)
│   ├── runtime.sh        # Container runtime operations
│   ├── operators.sh      # NFD and GPU operator installation
│   └── workloads.sh      # GPU workload deployment
├── resources/
│   ├── gpu-burn.yaml              # GPU test workload manifest
│   ├── nfd-operator-resources.yaml # NFD operator installation resources
│   └── gpu-operator-resources.yaml # GPU operator installation resources
├── steps/
│   ├── step-01.sh        # Install OpenShift cluster
│   ├── step-02.sh        # Verify container runtime (runc)
│   ├── step-03.sh        # Install NFD operator
│   ├── step-04.sh        # Install GPU operator (CDI disabled)
│   ├── step-05.sh        # Verify ClusterPolicy ready
│   ├── step-06.sh        # Deploy gpu-burn
│   ├── step-07.sh        # Delete gpu-burn
│   ├── step-08.sh        # Upgrade to 4.18.24
│   ├── step-09.sh        # Apply custom RHCOS image
│   ├── step-10.sh        # Verify runtime still runc
│   ├── step-11.sh        # Verify GPU operator and CDI
│   ├── step-12.sh        # Deploy gpu-burn post-upgrade
│   ├── step-13.sh        # Delete gpu-burn
│   ├── step-14.sh        # Change runtime to crun
│   ├── step-15.sh        # Verify runtime is crun
│   ├── step-16.sh        # Deploy gpu-burn with crun
│   ├── step-17.sh        # Scale out cluster
│   ├── step-18.sh        # Verify runtime on new node
│   └── step-19.sh        # Deploy gpu-burn on new node
└── README.md             # This file
```

## Error Handling

Each step script:
1. Validates prerequisites (KUBECONFIG, cluster access)
2. Executes the step logic
3. On failure, calls `fail_with_resume` which:
   - Displays a clear error message
   - Shows the current state and what was expected
   - Provides instructions on how to resume from that step
   - Exits with non-zero status

## Debugging

If a step fails:
1. Review the error message and logs above it
2. Manually inspect the cluster state: `export KUBECONFIG=cluster/ocpbugs-64821/auth/kubeconfig`
3. Check cluster version: `oc get clusterversion`
4. Debug the issue (e.g., check pod logs, node status, operator status)
5. Resume from the failed step: `./run-test.sh --resume-from <step-number>`

## Configuration

Key configuration variables in `lib/config.sh`:
- `INITIAL_VERSION`: Initial OpenShift version (default: 4.17.39, override via env var)
- `UPGRADE_VERSION`: Target upgrade version (default: 4.18.24, override via env var)
- `CLUSTER_NAME`: Cluster name (ocpbugs-64821)
- `WORKER_MACHINE_TYPE`: GPU instance type (g4dn.xlarge)
- `WORKER_COUNT`: Initial worker count (1)
- `GPU_BURN_DURATION`: Duration for gpu-burn workload in seconds (default: 60, override via env var)
- `CUSTOM_RHCOS_IMAGE`: Optional custom RHCOS image URL (e.g., `quay.io/my-registry/custom-image@sha256...`). If set, Step 9 will create and apply a MachineConfig to use this custom image.

**Note**: The default versions (4.17.39 → 4.18.24) have a valid upgrade path in Cincinnati. Pre-flight validation checks **both regular and conditional upgrade edges**, failing if no valid path exists. Conditional paths may have associated warnings/known issues that are displayed during validation.

### Customizing GPU Burn Duration

By default, gpu-burn runs for 60 seconds (just long enough to validate GPU functionality). You can customize this:

```bash
# Run gpu-burn for 5 minutes (300 seconds)
GPU_BURN_DURATION=300 ./run-test.sh

# Or combine with other environment variables
INITIAL_VERSION=4.17.44 GPU_BURN_DURATION=120 ./run-test.sh
```

## Notes

- `oc` must be available in system PATH
- Version-specific OpenShift installers are automatically downloaded as needed
- The entire test can take 2-3 hours due to cluster installation, upgrade, and node reconfiguration
- GPU driver installation can take 10-20 minutes (Step 5)
- Cluster upgrade can take 30-60 minutes (Step 8)
- Runtime change requires node reconfiguration and may take 10-15 minutes (Step 13)
- Each gpu-burn deployment waits for pod to be ready before proceeding
- Version verification is performed at critical points to catch any installation/upgrade issues early
