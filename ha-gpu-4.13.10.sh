#!/bin/sh

ansible-playbook create-cluster.yml -e "@sensitive-vars.yml" -e openshift_version=4.13.10 -e machine_type=g4dn.xlarge -e cluster_type=ha