#!/bin/sh
set -eu

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    echo "Usage: ./destroy.sh <cluster-name> [<openshift-version>]" >&2
    exit 64
fi

cluster_name=$1
cluster_dir="cluster/$cluster_name"
if [ "$#" -eq 2 ]; then
    installer="./installers/openshift-install-$2"
else
    installer=openshift-install
fi

if [ ! -x "$installer" ] && ! command -v "$installer" >/dev/null 2>&1; then
    echo "Installer not found: $installer" >&2
    echo "Pass the OpenShift version used to create the cluster." >&2
    exit 127
fi

if [ -d "$cluster_dir" ]; then
    chmod u+w "$cluster_dir"
fi

exec "$installer" destroy cluster --dir "$cluster_dir"
