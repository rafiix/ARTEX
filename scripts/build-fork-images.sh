#!/usr/bin/env bash
# kali-toolbox: build the fork's container images (amd64) and, only when
# PUSH=1, publish them to GHCR. Called by the fork-images job of .github/workflows/release.yml.
#
#   IMAGE_PREFIX  registry/owner prefix, e.g. ghcr.io/rafiix (required)
#   IMAGE_TAG     version tag, e.g. 0.7.3.1 (required)
#   PUSH          1 = push IMAGE_TAG, latest and EXTRA_TAGS; anything else = build only
#
# The stock images (artex, artex-runner, artex-worker, artex-egress-proxy) are
# published by the upstream jobs of release.yml as multi-arch images. This
# script builds them only as the base of the Kali images and never pushes them,
# so it cannot replace those multi-arch manifests with an amd64-only image.
#   EXTRA_TAGS    optional space-separated extra tags (push only)
#   ARTEX_VERSION / ARTEX_REVISION  labels passed to the upstream Dockerfiles
set -euo pipefail

: "${IMAGE_PREFIX:?IMAGE_PREFIX is required}"
: "${IMAGE_TAG:?IMAGE_TAG is required}"
PUSH="${PUSH:-0}"
ARTEX_VERSION="${ARTEX_VERSION:-$IMAGE_TAG}"
ARTEX_REVISION="${ARTEX_REVISION:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"
platform=linux/amd64
# GitHub runners can talk to Docker directly; this box needs sudo.
if docker info >/dev/null 2>&1; then DOCKER=(docker); else DOCKER=(sudo docker); fi

disk() { echo "--- disk ($1)"; df -h / /var/lib/docker 2>/dev/null | awk '!seen[$1]++'; "${DOCKER[@]}" system df || true; }

ref() { printf '%s/%s:%s' "$IMAGE_PREFIX" "$1" "$IMAGE_TAG"; }

# Build one image into the local daemon, tagged <prefix>/<name>:<tag>.
build() {
  local name="$1"; shift
  echo "::group::build $name"
  disk "before $name"
  "${DOCKER[@]}" build --platform "$platform" \
    --build-arg "ARTEX_VERSION=$ARTEX_VERSION" \
    --build-arg "ARTEX_REVISION=$ARTEX_REVISION" \
    -t "$(ref "$name")" "$@" .
  disk "after $name"
  echo "::endgroup::"
}

publish() {
  local name="$1" src t
  src="$(ref "$name")"
  [ "$PUSH" = 1 ] || return 0
  for t in "$IMAGE_TAG" latest ${EXTRA_TAGS:-}; do
    "${DOCKER[@]}" tag "$src" "$IMAGE_PREFIX/$name:$t"
    "${DOCKER[@]}" push "$IMAGE_PREFIX/$name:$t"
  done
}

disk start

# 1. Stock images, same Dockerfiles as the upstream release workflow.
build artex              -f Dockerfile
build artex-runner       -f Dockerfile.runner
build artex-worker       -f Dockerfile.worker
build artex-egress-proxy -f Dockerfile.egress-proxy
build artex-mcp-runtime  -f Dockerfile.mcp-rea --target runtime
publish artex-mcp-runtime

# Build caches of the stock builds are not needed any more; free the space
# before the large Kali layers are written.
"${DOCKER[@]}" builder prune -af >/dev/null || true

# 2. Kali images on top of the stock worker / MCP runtime built above.
kali_args=(
  -f deploy/kali/Dockerfile
  --build-arg "ARTEX_WORKER_IMAGE=$(ref artex-worker)"
  --build-arg "ARTEX_MCP_RUNTIME_IMAGE=$(ref artex-mcp-runtime)"
  --build-arg "KALI_SECLISTS=${KALI_SECLISTS:-0}"
)
build artex-worker-kali "${kali_args[@]}" --target worker
publish artex-worker-kali
build artex-mcp-kali "${kali_args[@]}" --target mcp
publish artex-mcp-kali

# 3. SearXNG MCP server and its one-destination relay.
build artex-mcp-searxng   -f deploy/searxng/Dockerfile
publish artex-mcp-searxng
build artex-searxng-relay -f deploy/searxng/Dockerfile.relay
publish artex-searxng-relay

# 4. Smoke tests on the local images.
echo "::group::smoke tests"
"${DOCKER[@]}" run --rm --platform "$platform" --entrypoint /bin/sh "$(ref artex-worker-kali)" \
  -c 'test -x /usr/local/bin/artex-exec-wrap && /usr/bin/nmap --version | head -1 && command -v msfconsole'
"${DOCKER[@]}" run --rm --platform "$platform" --entrypoint /bin/sh "$(ref artex-mcp-kali)" \
  -c 'test -x /usr/local/bin/artex-mcp-bridge && test -x /usr/local/bin/kali-mcp-stdio && test -x /usr/local/bin/hexstrike-mcp-stdio && echo mcp ok'
"${DOCKER[@]}" run --rm --platform "$platform" --entrypoint node "$(ref artex-mcp-searxng)" --version
echo "::endgroup::"

echo "--- built images"
"${DOCKER[@]}" images --format '{{.Repository}}:{{.Tag}} {{.Size}}' | grep "^$IMAGE_PREFIX/" | sort || true
disk end
