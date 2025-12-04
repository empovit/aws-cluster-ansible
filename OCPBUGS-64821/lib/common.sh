#!/usr/bin/env bash

# Common entry point - sources all library modules

set -uo pipefail

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source all library modules in order
source "${SCRIPT_DIR}/config.sh"
source "${SCRIPT_DIR}/utils.sh"
source "${SCRIPT_DIR}/cluster-ops.sh"
source "${SCRIPT_DIR}/runtime.sh"
source "${SCRIPT_DIR}/operators.sh"
source "${SCRIPT_DIR}/workloads.sh"
