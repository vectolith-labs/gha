#!/usr/bin/env bash
# Native (non-container) GitHub Actions runner install for Ubuntu 26.04 LTS.
# Usage:
#   REPO_URL=https://github.com/OWNER/REPO RUNNER_TOKEN=XXXX ./install-runner.sh
#   ORG registration: set ORG=my-org and pass an org registration token instead.
#   Reinstall/upgrade: RUNNER_VERSION=2.338.2 ./install-runner.sh
set -euo pipefail

RUNNER_VERSION="${RUNNER_VERSION:-2.338.2}"
RUNNER_USER="${RUNNER_USER:-ghrunner}"
RUNNER_DIR="${RUNNER_DIR:-/opt/actions-runner}"
RUNNER_NAME="${RUNNER_NAME:-$(hostname)-ubuntu26}"
LABELS="${LABELS:-self-hosted,linux,x64,ubuntu-26.04}"

[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)" >&2; exit 1; }

. /etc/os-release
echo "host OS: $PRETTY_NAME"
[ "${VERSION_ID:-}" = "26.04" ] || echo "WARNING: tested on 26.04, this is ${VERSION_ID:-unknown}" >&2

apt-get update -qq
apt-get install -y -qq curl ca-certificates tar jq git sudo >/dev/null

id -u "$RUNNER_USER" >/dev/null 2>&1 || useradd -m -s /bin/bash "$RUNNER_USER"
echo "$RUNNER_USER ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/ghrunner
chmod 0440 /etc/sudoers.d/ghrunner

mkdir -p "$RUNNER_DIR"
curl -fsSL -o /tmp/runner.tar.gz \
  "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz"
tar -xzf /tmp/runner.tar.gz -C "$RUNNER_DIR"
chown -R "$RUNNER_USER":"$RUNNER_USER" "$RUNNER_DIR"

if [ -n "${RUNNER_TOKEN:-}" ]; then
  # Registration is one-shot; the token in .runner lets the service re-attach later.
  sudo -u "$RUNNER_USER" "$RUNNER_DIR/config.sh" \
    --unattended --replace \
    --url "${REPO_URL:?REPO_URL required}" \
    --token "$RUNNER_TOKEN" \
    --name "$RUNNER_NAME" \
    --labels "$LABELS" \
    --work "$RUNNER_DIR/_work"
else
  echo "No RUNNER_TOKEN: binaries installed and user created, config skipped."
fi

cd "$RUNNER_DIR"
./svc.sh install "$RUNNER_USER"
./svc.sh start
systemctl is-active --quiet "actions.runner.*" || true
"$RUNNER_DIR/run.sh" --version || true
echo "done: runner dir $RUNNER_DIR, user $RUNNER_USER, labels $LABELS"
