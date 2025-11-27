#!/bin/sh

# Usage: VERSION=4.19.7 ./sno-gpu.sh
ansible-playbook create-cluster.yml \
    -e "@sensitive-vars.yml" \
    -e openshift_version=${VERSION} \
    -e machine_type=g4dn.2xlarge \
    -e cluster_type=sno \
    -e tech_preview=false