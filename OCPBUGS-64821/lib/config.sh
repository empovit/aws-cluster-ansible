#!/usr/bin/env bash

# Configuration for OCPBUGS-64821 test automation

set -uo pipefail

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TEST_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
RESOURCES_DIR="${TEST_DIR}/resources"

# Configuration
INITIAL_VERSION="${INITIAL_VERSION:-4.17.39}"  # Can be overridden via environment variable
UPGRADE_VERSION="${UPGRADE_VERSION:-4.18.24}"  # Can be overridden via environment variable
CLUSTER_NAME="ocpbugs-64821"
CLUSTER_DIR="${REPO_ROOT}/cluster/${CLUSTER_NAME}"
KUBECONFIG="${CLUSTER_DIR}/auth/kubeconfig"
WORKER_MACHINE_TYPE="g4dn.xlarge"
CONTROL_PLANE_COUNT=3
WORKER_COUNT=1

# GPU workload configuration
GPU_BURN_DURATION="${GPU_BURN_DURATION:-60}"  # Duration in seconds (default: 60s for quick validation)

# Upgrade configuration
ALLOW_NOT_RECOMMENDED="${ALLOW_NOT_RECOMMENDED:-true}"  # Allow not-recommended upgrades (default: true)

# Custom RHCOS image configuration
CUSTOM_RHCOS_IMAGE="${CUSTOM_RHCOS_IMAGE:-}"  # Optional custom RHCOS image URL (e.g., quay.io/my-registry/custom-image@sha256...)

