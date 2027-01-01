#!/usr/bin/env bash
# kali-toolbox: pull the fork's GHCR images and give the Kali MCP image the
# local name that deploy/kali/mcp-profiles.ghcr.json refers to.
# Run from the directory with the compose files and .env. See docs/FORK_IMAGES.md.
set -euo pipefail

tag="${ARTEX_FORK_IMAGE_TAG:-}"
if [ -z "$tag" ] && [ -f .env ]; then
  tag="$(sed -nE 's/^[[:space:]]*ARTEX_FORK_IMAGE_TAG=([^[:space:]#]+).*/\1/p' .env | tail -n1)"
fi
tag="${tag:-0.7.3.1}"

if docker info >/dev/null 2>&1; then DOCKER=(docker); else DOCKER=(sudo docker); fi

"${DOCKER[@]}" compose -f docker-compose.ghcr.yml -f docker-compose.ghcr-fork.yml --profile build-only pull
"${DOCKER[@]}" tag "ghcr.io/rafiix/artex-mcp-kali:${tag}" artex-mcp-kali:local
echo "Tagged ghcr.io/rafiix/artex-mcp-kali:${tag} as artex-mcp-kali:local"
echo "Start with: docker compose -f docker-compose.ghcr.yml -f docker-compose.ghcr-fork.yml up -d"
