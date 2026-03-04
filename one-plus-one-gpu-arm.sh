#!/bin/sh

ansible-playbook create-cluster.yml \
    -e "@sensitive-vars.yml" \
    -e openshift_version=${VERSION} \
    -e architecture=arm64 \
    -e cluster_type=ha \
    -e worker_count=1 \
    -e control_plane_count=1 \
    -e machine_type=g5g.2xlarge \
    -e tech_preview=false \
    -e aws_region=us-east-1