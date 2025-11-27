#!/bin/sh

# Usage: VERSION=4.13.10 ./ha.sh
ansible-playbook create-cluster.yml \
    -e "@sensitive-vars.yml" \
    -e openshift_version=${VERSION} \
    -e cluster_type=ha