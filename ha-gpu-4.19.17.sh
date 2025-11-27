#!/bin/sh

ansible-playbook create-cluster.yml \
    -e "@sensitive-vars.yml" \
    -e openshift_version=4.19.17 \
    -e cluster_type=ha \
    -e worker_count=0 \
    -e machine_type=g4dn.xlarge \
    -e tech_preview=false \
    -e aws_region=us-east-1