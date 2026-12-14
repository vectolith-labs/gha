#!/usr/bin/env bash
# Native GitHub Actions runner install for a dedicated Ubuntu 26.04 LTS host.
#
# systemd only, no container: the service is registered with svc.sh and runs as a
# dedicated unprivileged user, so it comes back on its own after a reboot and
# keeps polling between jobs (no --ephemeral).
#
# Usage:
#   REPO_URL=https://github.com/OWNER/REPO RUNNER_TOKEN=XXXX ./install-runner.sh
#   Org registration: ORG=my-org REPO_URL=https://github.com/my-org RUNNER_TOKEN=XXXX ./install-runner.sh
#   Reinstall/upgrade the binaries: RUNNER_VERSION=2.338.2 ./install-runner.sh
#
# The registration token is one-shot and expires after an hour; mint it
# immediately before running this, e.g.
#   gh api -X POST orgs/ORG/actions/runners/registration-token --jq .token
# Already-configured runners keep their registration, so a re-run without a token
# only refreshes binaries and the toolchain.
set -euo pipefail

RUNNER_VERSION="${RUNNER_VERSION:-2.338.2}"
RUNNER_USER="${RUNNER_USER:-ghrunner}"
RUNNER_DIR="${RUNNER_DIR:-/opt/actions-runner}"
RUNNER_NAME="${RUNNER_NAME:-$(hostname)-ubuntu26}"
NODE_MAJOR="${NODE_MAJOR:-26}"

case "$(uname -m)" in
  x86_64) RUNNER_ARCH="x64"; ARCH_LABEL="x64" ;;
  aarch64|arm64) RUNNER_ARCH="arm64"; ARCH_LABEL="arm64" ;;
  *)
    echo "ERROR: unsupported host architecture: $(uname -m)" >&2
    exit 1
    ;;
esac
LABELS="${LABELS:-self-hosted,linux,ubuntu-26.04,gha,${ARCH_LABEL}}"

[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)" >&2; exit 1; }

. /etc/os-release
echo "host OS: $PRETTY_NAME"
[ "${VERSION_ID:-}" = "26.04" ] || echo "WARNING: tested on 26.04, this is ${VERSION_ID:-unknown}" >&2

# systemd must be PID 1 for svc.sh to work. Fail loudly rather than installing a
# runner nothing will supervise.
if [ "$(ps -p 1 -o comm=)" != "systemd" ]; then
  echo "ERROR: PID 1 is not systemd; this installer needs a real host, not a container or a WSL stub." >&2
  exit 1
fi

# KVM is optional for the runner. Workflows that require hardware virtualization
# must check for it themselves; ordinary CPU-only jobs remain supported.
if [ -e /dev/kvm ]; then
  echo "kvm: /dev/kvm present"
else
  echo "kvm: absent (optional; CPU-only jobs are supported)"
fi

apt-get update -qq
apt-get install -y -qq curl ca-certificates tar jq git sudo unzip rsync \
  build-essential cmake ninja-build pkg-config \
  python3 python3-venv python3-pip libssl-dev zlib1g-dev >/dev/null

# Node lives on the host, at the major we ask for, not borrowed from anybody's
# working machine.
if ! command -v node >/dev/null 2>&1 || [ "$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null)" != "$NODE_MAJOR" ]; then
  echo "installing Node ${NODE_MAJOR}.x from NodeSource"
  curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash - >/dev/null
  apt-get install -y -qq nodejs >/dev/null
fi
echo "node: $(node --version)  npm: $(npm --version)"

id -u "$RUNNER_USER" >/dev/null 2>&1 || useradd -m -s /bin/bash "$RUNNER_USER"
# The runner drives sudo for toolchain installs in its jobs; keep it passwordless.
echo "$RUNNER_USER ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/$RUNNER_USER"
chmod 0440 "/etc/sudoers.d/$RUNNER_USER"
if getent group kvm >/dev/null 2>&1; then
  usermod -aG kvm "$RUNNER_USER"
fi

mkdir -p "$RUNNER_DIR"
curl -fsSL -o /tmp/runner.tar.gz \
  "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-${RUNNER_ARCH}-${RUNNER_VERSION}.tar.gz"
tar -xzf /tmp/runner.tar.gz -C "$RUNNER_DIR"
rm -f /tmp/runner.tar.gz
"$RUNNER_DIR/bin/installdependencies.sh"
chown -R "$RUNNER_USER":"$RUNNER_USER" "$RUNNER_DIR"

if [ -n "${RUNNER_TOKEN:-}" ]; then
  : "${REPO_URL:?REPO_URL required when a token is given}"
  # No --ephemeral: one registration, then it polls for jobs for as long as the service runs.
  sudo -u "$RUNNER_USER" -- "$RUNNER_DIR/config.sh" \
    --unattended --replace \
    --url "$REPO_URL" \
    --token "$RUNNER_TOKEN" \
    --name "$RUNNER_NAME" \
    --labels "$LABELS" \
    --work "$RUNNER_DIR/_work"
else
  echo "no RUNNER_TOKEN: binaries and toolchain installed, registration skipped"
fi

cd "$RUNNER_DIR"
if [ ! -f .runner ]; then
  echo "nothing configured yet; re-run with REPO_URL and RUNNER_TOKEN to register" >&2
  exit 0
fi

# svc.sh writes the unit it creates to $RUNNER_DIR/.service.
[ -f .service ] && ./svc.sh stop >/dev/null 2>&1 || true
./svc.sh install "$RUNNER_USER" >/dev/null
./svc.sh start >/dev/null

SVC="$(cat "$RUNNER_DIR/.service" 2>/dev/null || true)"
if [ -n "$SVC" ]; then
  systemctl is-active --quiet "$SVC" && echo "service: $SVC active" || echo "service: $SVC NOT active" >&2
  systemctl show -p Restart "$SVC" --value | sed 's/^/restart policy: /'
else
  echo "WARNING: could not read the service name from $RUNNER_DIR/.service" >&2
fi

echo "done: runner dir $RUNNER_DIR, user $RUNNER_USER, labels $LABELS"
echo "status:  systemctl status 'actions.runner.*'"
echo "restart: systemctl restart 'actions.runner.*'"
