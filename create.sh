#!/bin/sh
set -eu

if [ "$#" -lt 2 ]; then
    echo "Usage: ./create.sh <ha|sno> <openshift-version> [ansible-playbook arguments]" >&2
    echo "Set VARS_FILE to override the default vars.yml." >&2
    exit 64
fi

cluster_type=$1
openshift_version=$2
shift 2
vars_file=${VARS_FILE:-vars.yml}
exec ansible-playbook create-cluster.yml \
    -e "@$vars_file" \
    -e "cluster_type=$cluster_type" \
    -e "openshift_version=$openshift_version" \
    "$@"
