# Ubuntu 26.04 LTS runner (systemd, dedicated host)

Self-hosted GitHub Actions runner on a dedicated Ubuntu 26.04 LTS (Resolute
Raccoon) host, installed by `install-runner.sh` and supervised by systemd. It
registers once, keeps polling between jobs, and comes back on its own after a
reboot.

Default labels: `self-hosted, linux, x64, ubuntu-26.04`. Runner version is
pinned by `RUNNER_VERSION` (currently 2.338.2).

## What the host must be

- Ubuntu 26.04 LTS, x86_64, 2 vCPU / 4 GB floor, 8 GB if you build C++.
- **Real kernel with systemd as PID 1.** A container image or a WSL stub has no
  systemd to supervise the service, so the installer refuses to run there.
- **`/dev/kvm` present** for the vm sandbox (hardware virtualization passed
  through to this host). The installer warns if it is missing; the runner itself
  still starts, but vm jobs will not.
- Outbound HTTPS to github.com and the artifact/CDN hosts.

## Install

The registration token is one-shot and expires after an hour, so mint one
immediately before running this:

```sh
REPO=vectolith/blud
TOKEN=$(gh api -X POST "repos/$REPO/actions/runners/registration-token" --jq .token)
sudo REPO_URL="https://github.com/$REPO" RUNNER_TOKEN="$TOKEN" ./install-runner.sh
```

Org registration instead of a repo: `ORG=my-org` and an org registration token,
with `REPO_URL=https://github.com/my-org`.

What it does, in order: checks PID 1 is systemd, checks `/dev/kvm`, installs the
build toolchain (`build-essential`, `cmake`, `ninja-build`, `pkg-config`,
python3 with venv and pip, `libssl-dev`, `zlib1g-dev`, `git`, `curl`, `jq`,
`unzip`, `rsync`), installs **Node 26 LTS from NodeSource on the host** rather
than borrowing a version from anywhere else, creates the unprivileged
`ghrunner` user (override with `RUNNER_USER`) in the `kvm` group, unpacks the
runner into `/opt/actions-runner`, registers it with `--unattended --replace`
and **without `--ephemeral`**, then installs and starts the systemd unit with
`svc.sh`.

Run it again with a newer `RUNNER_VERSION` to upgrade the binaries; run it with
no token to refresh the toolchain only. An existing registration is reused, not
thrown away.

## Status and restart

The unit is named by `svc.sh`, as
`actions.runner.<owner>-<repo>.<runner-name>.service`, and its name is recorded
in `/opt/actions-runner/.service`.

```sh
sudo systemctl status 'actions.runner.*'      # current state, last lines
sudo systemctl restart 'actions.runner.*'     # restart after a config or host change
sudo journalctl -u 'actions.runner.*' -f      # follow the runner's own log
sudo systemctl is-enabled 'actions.runner.*'  # must be enabled to survive a reboot
```

If a host ever carries more than one runner unit, the glob matches more than one
service; use the exact name from `/opt/actions-runner/.service` instead.

## Verifying it is really there

`systemctl` proves the process is supervised. It does not prove GitHub accepts
it. Both checks, in this order:

```sh
systemctl is-active "$(cat /opt/actions-runner/.service)"     # active
gh api "repos/$REPO/actions/runners" --jq '.runners[] | {name, status, busy}'
```

The second must print `"status": "online"`. A runner that is `active` locally
but `offline` in the API has a registration or network problem, not a service
problem.

## Requirements the installer cannot satisfy

- Virtualization: if `/dev/kvm` is absent, enable VT-x/AMD-V in firmware and
  pass it through to the host. Nothing in this script can create it.
- Android builds need the SDK installed on the host (or a workflow step that
  installs it); the installer does not add it.
- iOS cannot be built on Linux at all: that needs a Mac or a cloud macOS/ EAS
  build.

## Other hosts

`Dockerfile`, `docker-compose.yml` and `start.sh` in this directory are the
container variant. They are not the supported path on a dedicated host and are
not verified on the current infrastructure: the container route was ruled out
there (no working runtime, no systemd as PID 1). Use the systemd install above.

This runner definition is maintained by Vectolith Labs.
