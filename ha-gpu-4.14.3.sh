#!/bin/sh

ansible-playbook create-cluster.yml -e "@sensitive-vars.yml" -e openshift_version=4.14.3 -e machine_type=g4dn.xlarge -e cluster_type=ha -e tech_preview=true