#!/usr/bin/env bash
# Container entrypoint: register a persistent runner once, then keep taking jobs.
# Required env: REPO_URL, RUNNER_TOKEN (registration token, minted just before first start)
set -euo pipefail

: "${REPO_URL:?REPO_URL is required}"
: "${RUNNER_TOKEN:?RUNNER_TOKEN is required}"
RUNNER_NAME="${RUNNER_NAME:-$(hostname)}"
LABELS="${LABELS:-self-hosted,linux,x64,ubuntu-26.04}"

cd /home/runner/actions-runner

# A container that restarts keeps its registration, so only configure when there
# is no config yet. This is what keeps the runner up between jobs: no --ephemeral,
# no per-job re-registration with a token that has already expired.
if [ -f .runner ]; then
  echo "runner already configured, reusing it"
else
  ./config.sh --unattended --replace \
    --url "$REPO_URL" \
    --token "$RUNNER_TOKEN" \
    --name "$RUNNER_NAME" \
    --labels "$LABELS" \
    --work _work
fi

./run.sh
