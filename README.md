# gha

GitHub Actions helpers (self-hosted runner container for DGX Spark).

Mirror of https://github.com/ggml-org/gha, maintained by Vectolith Labs
(https://github.com/vectolith-labs). Upstream ships no LICENSE file, so no
licence is asserted here; original authorship stays with the ggml-org
contributors. Only self-reference links and runner image names were rebranded.

## Contents

- `dgx-spark/` - upstream DGX Spark runner container (Dockerfile, setup.sh,
  start.sh, fleet.sh, Vulkan notes)
- `ubuntu-26.04/` - Vectolith addition: self-hosted runner for Ubuntu 26.04 LTS,
  native systemd install or ephemeral Docker fleet, labels
  `self-hosted, linux, x64, ubuntu-26.04`
