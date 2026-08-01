#!/bin/sh
# Runs the Claude Code CLI unattended inside the afkbot container, with no
# host involvement beyond starting it. Network egress is restricted to
# allowed-domains.txt via egress-proxy (see docker-compose.<stack>.yml).
#
# Usage: docker/run-afkbot.sh "<prompt>"
# Auth:  set CLAUDE_CODE_OAUTH_TOKEN (recommended — generate via
#        `claude setup-token`) or ANTHROPIC_API_KEY in your shell, or copy
#        docker/.env.example to docker/.env and fill one in (gitignored;
#        never commit a real value). See docs/adr/0005-devcontainer-claude-auth.md.
set -eu

cd "$(dirname "$0")"

if [ -z "${1:-}" ]; then
  echo "Usage: $0 \"<prompt>\"" >&2
  exit 1
fi

COMPOSE_FILE=$(ls docker-compose.*.yml 2>/dev/null | head -1)
if [ -z "$COMPOSE_FILE" ]; then
  echo "No docker-compose.*.yml found in docker/ — run /devcontainer-setup first." >&2
  exit 1
fi

if [ -z "${CLAUDE_CODE_OAUTH_TOKEN:-}" ] && [ -z "${ANTHROPIC_API_KEY:-}" ] && [ ! -f .env ]; then
  echo "Neither CLAUDE_CODE_OAUTH_TOKEN nor ANTHROPIC_API_KEY is set, and docker/.env doesn't exist." >&2
  echo "Copy docker/.env.example to docker/.env and fill one in, or export one in your shell." >&2
  exit 1
fi

docker compose -f "$COMPOSE_FILE" up -d --build
# --agent implementer: required to actually scope this process to
# implementer.md's tool allowlist/instructions — `claude <agent-name>` only
# applies frontmatter when named explicitly via --agent, not implicitly (see
# docs/adr/0004-permissions-are-project-wide.md). --dangerously-skip-permissions
# is safe here specifically because afkbot's network is already locked down
# to allowed-domains.txt via egress-proxy — the sandboxed-with-no-internet-
# access case the flag is meant for.
docker compose -f "$COMPOSE_FILE" exec afkbot \
  claude --agent implementer --dangerously-skip-permissions -p "$1"
