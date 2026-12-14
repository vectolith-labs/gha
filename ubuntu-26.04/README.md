# Ubuntu 26.04 LTS runner (systemd, dedicated host)

Self-hosted GitHub Actions runner on a dedicated Ubuntu 26.04 LTS host,
installed by `install-runner.sh` and supervised by systemd. It registers once,
keeps polling between jobs, and starts again after a reboot.

Supported architectures: x86_64 and aarch64. The installer selects the matching
official GitHub Actions runner archive and adds the matching architecture label.

Default labels:
- x86_64: `self-hosted,linux,ubuntu-26.04,gha,x64`
- aarch64: `self-hosted,linux,ubuntu-26.04,gha,arm64`

## Host requirements

- Ubuntu 26.04 LTS on x86_64 or aarch64.
- A real host with systemd as PID 1. Containers and WSL stubs are not supported
  by this systemd installation path.
- CPU-only operation is supported. NVIDIA GPU and `/dev/kvm` are optional.
  Workflows that need either capability must check for it explicitly.
- Outbound HTTPS to GitHub, NodeSource (when Node 26 must be installed), and
  the runner artifact/CDN hosts.

## Install

The registration token is one-shot and expires after an hour. Mint it
immediately before installing. For an organization-level runner:

```sh
ORG=vectolith-labs
TOKEN=$(gh api -X POST "orgs/$ORG/actions/runners/registration-token" --jq .token)
sudo env REPO_URL="https://github.com/$ORG" RUNNER_TOKEN="$TOKEN" ./install-runner.sh
```

For a repository-level runner:

```sh
REPO=vectolith-labs/REPOSITORY
TOKEN=$(gh api -X POST "repos/$REPO/actions/runners/registration-token" --jq .token)
sudo env REPO_URL="https://github.com/$REPO" RUNNER_TOKEN="$TOKEN" ./install-runner.sh
```

The installer:
1. Requires root and systemd as PID 1.
2. Detects x86_64 or aarch64 and selects the corresponding runner archive.
3. Reports KVM availability without requiring it.
4. Installs the build toolchain and Node 26 LTS.
5. Creates the unprivileged `ghrunner` account (override with `RUNNER_USER`).
6. Installs runner dependencies, configures the runner, and installs its systemd
   service. The runner is persistent, not `--ephemeral`.

The runner account currently has passwordless sudo because existing build jobs
may install system packages. Treat workflows allowed to execute on this runner
as trusted code.

Re-running with a fresh registration token uses `--replace`. Re-running without
a token refreshes the binaries and toolchain while retaining an existing
registration.

## Verify

Check the service on the host:

```sh
SERVICE=$(sudo cat /opt/actions-runner/.service)
sudo systemctl is-active "$SERVICE"
sudo systemctl is-enabled "$SERVICE"
```

Then run **Actions → Self-hosted runner smoke test → Run workflow** in this
repository. It verifies Ubuntu 26.04, architecture, systemd, the build
toolchain, and that GPU/KVM are not prerequisites.

A green workflow run proves GitHub assigned and executed a job on this runner.
A locally active systemd service alone does not prove that GitHub sees it as
online.

## Status and restart

```sh
sudo systemctl status "$(sudo cat /opt/actions-runner/.service)"
sudo systemctl restart "$(sudo cat /opt/actions-runner/.service)"
sudo journalctl -u "$(sudo cat /opt/actions-runner/.service)" -f
```

## Limitations

- A workflow requiring hardware virtualization must check for `/dev/kvm`; this
  runner does not create or emulate KVM.
- Android SDK installation is workflow-specific and is not included.
- iOS builds require macOS and cannot run on this Linux host.

The Docker files in this directory are a separate experimental path. The
supported dedicated-host installation is the systemd installer described above.
