# Agent notes

- Keep this repository as small automation, not a product.
- Breaking changes are acceptable. Prefer the smallest complete change.
- Read `README.md` before changing commands.
- The primary use cases are a GPU single-node cluster and an HA cluster with GPU workers.
- `vars.yml`, `*vars.yml`, `cluster/`, `.venv/`, and downloaded installers are local data. Do not read or print secret files.
- Run `ansible-playbook --syntax-check create-cluster.yml` after playbook changes.
- Run `sh -n` on changed shell scripts.
- The expected load is one user creating or deleting one cluster at a time. Do not add concurrency support.
