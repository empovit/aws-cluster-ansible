#!/bin/sh

ansible-playbook create-cluster.yml \
    -e "@sensitive-vars.yml" \
    -e openshift_version=${VERSION} \
    -e cluster_type=ha \
    -e worker_count=1 \
    -e control_plane_count=1 \
    -e machine_type=g4dn.xlarge \
    -e tech_preview=false \
    -e aws_region=us-east-1