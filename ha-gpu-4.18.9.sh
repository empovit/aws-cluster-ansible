#!/bin/sh

ansible-playbook create-cluster.yml -e "@sensitive-vars.yml" -e openshift_version=4.18.9 -e cluster_type=ha -e worker_count=2 -e machine_type=g4dn.xlarge -e tech_preview=false