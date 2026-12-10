# Ubuntu 26.04 LTS runner

Self-hosted GitHub Actions runners on Ubuntu 26.04 LTS (Resolute Raccoon),
in the same spirit as the dgx-spark set: one small script or container that
turns a box you own into a runner with a predictable label set.

Default labels: `self-hosted, linux, x64, ubuntu-26.04`
Runner version is pinned to 2.338.2 in both `install-runner.sh` and `Dockerfile`.

This runner definition is maintained by Vectolith Labs.

## Native install

Full machine, systemd service, survives reboots - for a persistent build box.

    gh auth login   # or mint a token yourself
    TOKEN=$(gh api -X POST repos/OWNER/REPO/actions/runners/registration-token --jq .token)
    sudo REPO_URL=https://github.com/OWNER/REPO RUNNER_TOKEN=$TOKEN ./install-runner.sh

Registration tokens expire after one hour, so mint one immediately before use.

## Container

Ephemeral, one job per container, good for a fleet:

    docker build -t vectolith-labs/gha-ubuntu26:latest .
    REPO_URL=https://github.com/OWNER/REPO RUNNER_TOKEN=$TOKEN docker compose up -d --scale runner=2

Ephemeral runners re-register for every job, so the token must be fresh; for a
long-lived fleet use a GitHub App installation token instead of a PAT.

## Using it from a workflow

    jobs:
      build:
        runs-on: [self-hosted, linux, x64, ubuntu-26.04]
        steps:
          - name: Checkout source
            shell: bash
            run: |
              git init .
              git remote add origin "https://github.com/${GITHUB_REPOSITORY}.git"
              git fetch --depth=1 origin "${GITHUB_SHA}"
              git checkout --detach FETCH_HEAD

`example-workflow.yml` is a ready-made smoke test that asserts the host really
is 26.04 and that the toolchain is present.

## Requirements

- Ubuntu 26.04 LTS, x86_64 (arm64 works: change RUNNER_ARCH and the URL suffix to arm64)
- 2 vCPU / 4 GB feels like the floor; 8 GB if you build C++ projects
- Outbound HTTPS to github.com and the artifact/CDN hosts
