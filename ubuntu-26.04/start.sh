#!/usr/bin/env bash
# Container entrypoint: register an ephemeral runner, run exactly one job, exit.
# Required env: REPO_URL, RUNNER_TOKEN (registration token, minted just before start)
set -euo pipefail

: "${REPO_URL:?REPO_URL is required}"
: "${RUNNER_TOKEN:?RUNNER_TOKEN is required}"
RUNNER_NAME="${RUNNER_NAME:-$(hostname)}"
LABELS="${LABELS:-self-hosted,linux,x64,ubuntu-26.04}"

cd /home/runner/actions-runner

./config.sh --unattended --replace --ephemeral \
  --url "$REPO_URL" \
  --token "$RUNNER_TOKEN" \
  --name "$RUNNER_NAME" \
  --labels "$LABELS" \
  --work _work

cleanup() {
  ./config.sh remove --token "$(curl -sX POST \
    -H "Authorization: token ${GH_TOKEN:-}" \
    -H "Accept: application/vnd.github+json" \
    "${REPO_URL/\.git/}"'/actions/runners/remove-token' | jq -r .token)" || true
}
trap cleanup EXIT

./run.sh
