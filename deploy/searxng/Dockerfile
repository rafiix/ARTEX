# syntax=docker/dockerfile:1
#
# kali-toolbox: SearXNG MCP server (mcp-searxng) for the owner's own SearXNG.
# See docs/SEARXNG_MCP.md and docker-compose.searxng.yml.
#
# The npm release tarball of mcp-searxng 2.16.0 is vendored and checked by
# SHA-512 (npm integrity sha512-g9TJEUynavxdiHcsZVjZaDfFx7bwoUrOq0objbmep3jhVevB+zrSCiu4t2qGb/d5Qr6P1YbDhTtNgoaNLkbxmA==).
# Its dist/ is byte-identical to a build of git tag v2.16.0 (commit 4f7f181).
# Runtime dependencies come from the lockfile of that tag (npm ci, integrity
# hashes, lifecycle scripts disabled). Nothing is installed at runtime.

FROM node:22-alpine@sha256:83d923b3c7447fd998cbada9d918d67f64efc7375a104f4ce681f0e8cd496400 AS deps
WORKDIR /app
COPY deploy/searxng/package.json deploy/searxng/package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund && npm cache clean --force

FROM node:22-alpine@sha256:83d923b3c7447fd998cbada9d918d67f64efc7375a104f4ce681f0e8cd496400
COPY deploy/searxng/mcp-searxng-2.16.0.tgz /tmp/mcp-searxng.tgz
RUN echo "83d4c9114ca76afc5d88772c6558d96837c5c7b6f0a14aceab4a1b8db99ea778e155ebc1fb3ad20a2bb8b76a866ff77942be8fd586c3853b4d82868d2e46f198  /tmp/mcp-searxng.tgz" | sha512sum -c - \
    && mkdir -p /app && tar -xzf /tmp/mcp-searxng.tgz -C /app --strip-components=1 && rm /tmp/mcp-searxng.tgz \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx /opt/yarn* /usr/local/bin/yarn /usr/local/bin/yarnpkg
COPY --from=deps /app/node_modules /app/node_modules
WORKDIR /app
ENV NODE_ENV=production
# node:alpine ships uid 1000 "node"; the server needs no root and no writes.
USER 1000:1000
EXPOSE 3000
ENTRYPOINT ["node", "dist/cli.js"]
