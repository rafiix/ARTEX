#!/bin/sh
# Forwards TCP :8080 to SEARXNG_UPSTREAM_HOST:SEARXNG_UPSTREAM_PORT and nowhere else.
set -eu
host="${SEARXNG_UPSTREAM_HOST:-}"
port="${SEARXNG_UPSTREAM_PORT:-8080}"
if [ -z "$host" ]; then
  echo "relay: SEARXNG_UPSTREAM_HOST is not set" >&2
  exit 1
fi
case "$host" in
  *[!A-Za-z0-9._:-]*) echo "relay: invalid SEARXNG_UPSTREAM_HOST" >&2; exit 1 ;;
esac
case "$port" in
  ''|*[!0-9]*) echo "relay: invalid SEARXNG_UPSTREAM_PORT" >&2; exit 1 ;;
esac
case "$host" in
  *:*) dest="TCP6:[$host]:$port" ;;
  *) dest="TCP:$host:$port" ;;
esac
echo "relay: listening on :8080, forwarding to $host:$port" >&2
exec socat TCP-LISTEN:8080,fork,reuseaddr "$dest"
