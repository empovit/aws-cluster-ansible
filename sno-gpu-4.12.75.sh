#!/bin/sh

ansible-playbook create-cluster.yml -e "@sensitive-vars.yml" -e openshift_version=4.12.75 -e machine_type=g4dn.2xlarge -e cluster_type=sno -e tech_preview=false