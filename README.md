# OpenShift clusters on AWS

This repository creates and deletes OpenShift clusters on AWS with one Ansible playbook. Its primary use is NVIDIA GPU work. The two normal cluster shapes are a GPU single-node cluster and an HA cluster with GPU workers.

**Warning:** Do not manually delete `cluster/<cluster-name>`. The directory contains the installer state that `openshift-install` needs to delete the AWS resources.

## Requirements

- AWS credentials and permissions for OpenShift installation
- Ansible
- `oc`
- `curl`
- `tar`
- An OpenShift pull secret
- An SSH public key

## Configure

Create `vars.yml` in the repository root. Git ignores this file. The base domain must be a public Route 53 zone that your AWS account controls.

```yaml
base_domain: example.com
cluster_name: demo
pull_secret: '{"auths": {}}'
ssh_key: ssh-ed25519 AAAA... your-key-comment
```

Replace the pull secret and SSH key with your values.

## Common NVIDIA GPU instance types

| Instance type | Architecture | Often used for |
|---|---|---|
| `g4dn.xlarge` | `amd64` | HA cluster with a GPU worker |
| `g4dn.2xlarge` | `amd64` | GPU single-node cluster |
| `g5g.2xlarge` | `arm64` | HA cluster with a GPU worker |

Check that your AWS region offers the instance type and that your quota is sufficient.

## Create a cluster

Run:

```sh
./create.sh <ha|sno> <openshift-version> [ansible-playbook arguments]
```

GPU single-node example:

```sh
./create.sh sno 4.19.7 \
  -e machine_type=g4dn.2xlarge \
  -e tech_preview=false
```

HA cluster with one GPU worker:

```sh
./create.sh ha 4.19.17 \
  -e worker_count=1 \
  -e machine_type=g4dn.xlarge \
  -e tech_preview=false \
  -e aws_region=us-east-1
```

One-control-plane, one-GPU-worker ARM64 example:

```sh
./create.sh ha <openshift-version> \
  -e architecture=arm64 \
  -e worker_count=1 \
  -e control_plane_count=1 \
  -e machine_type=g5g.2xlarge \
  -e tech_preview=false \
  -e aws_region=us-east-1
```

For an HA cluster, `machine_type` applies to workers only.

## Nightly installers

`download-installer.sh` downloads official stable installers only. To use a nightly installer, download it manually and save it as:

```text
installers/openshift-install-<version>
```

Make the file executable. Then create the cluster with the same version:

```sh
./create.sh <ha|sno> <version>
```

If that file exists, the playbook uses it and does not try to download a stable installer.

Nightly installers pull release images from `registry.ci.openshift.org`. Refresh the credentials for that registry in `pull_secret` before you continue. The create command asks for this confirmation because the credentials may expire.

The default variables file is `vars.yml`. To use a different variables file, set `VARS_FILE`:

```sh
VARS_FILE=my-vars.yml ./create.sh ha 4.19.17
```

## Delete a cluster

Run:

```sh
./destroy.sh <cluster-name> [<openshift-version>]
```

The version selects the same installer used for creation. If you omit it, `openshift-install` must be in `PATH`.

After installation, the playbook makes `cluster/<cluster-name>` read-only. This makes accidental deletion harder. `destroy.sh` adds owner write permission before it runs `openshift-install`, because the installer must update state while it deletes the AWS resources.


## GPU check

Install the NVIDIA GPU Operator first. Then run the included GPU workload:

```sh
oc apply -f gpu-burn.yaml
```

## Repository layout

- `create.sh`: create a cluster
- `destroy.sh`: delete a cluster
- `create-cluster.yml`: installation playbook
- `templates/`: install configuration templates
- `installers/`: installer download helper
- `gpu-burn.yaml`: GPU test workload
