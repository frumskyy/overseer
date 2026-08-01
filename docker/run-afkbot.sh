#!/bin/sh
# Runs the Claude Code CLI unattended inside the afkbot container, with no
# host involvement beyond starting it. Network egress is restricted to
# allowed-domains.txt via egress-proxy (see docker-compose.electron.yml).
#
# Usage: docker/run-afkbot.sh "<prompt>"
# Auth:  set ANTHROPIC_API_KEY in your shell, or copy docker/.env.example to
#        docker/.env and fill it in (gitignored; never commit a real key).
set -eu

cd "$(dirname "$0")"

if [ -z "${1:-}" ]; then
  echo "Usage: $0 \"<prompt>\"" >&2
  exit 1
fi

if [ -z "${ANTHROPIC_API_KEY:-}" ] && [ ! -f .env ]; then
  echo "ANTHROPIC_API_KEY is not set and docker/.env doesn't exist." >&2
  echo "Copy docker/.env.example to docker/.env and fill it in, or export ANTHROPIC_API_KEY." >&2
  exit 1
fi

docker compose -f docker-compose.electron.yml up -d --build
# --dangerously-skip-permissions is safe here specifically because afkbot's
# network is already locked down to allowed-domains.txt via egress-proxy —
# this is the sandboxed-with-no-internet-access case the flag is meant for.
docker compose -f docker-compose.electron.yml exec afkbot \
  claude -p --dangerously-skip-permissions "$1"
