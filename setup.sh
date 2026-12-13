#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if [[ ! -f .env ]]; then
    echo "ERROR: .env is missing; copy .env.example to .env first." >&2
    exit 1
fi

if [[ ! -s secrets/verdict_api_key ]]; then
    echo "ERROR: secrets/verdict_api_key is missing or empty." >&2
    exit 1
fi

mkdir -p reports

cleanup() {
    local exit_code=$?
    trap - EXIT
    docker compose --profile test down || true
    exit "$exit_code"
}
trap cleanup EXIT

docker compose --profile test up \
    --build \
    --abort-on-container-exit \
    --exit-code-from tests
