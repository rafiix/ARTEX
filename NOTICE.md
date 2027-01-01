NOTICE
======

This repository, https://github.com/rafiix/ARTEX, is a modified fork of
ARTEX by BaaRai (https://github.com/BaaRai/ARTEX).

License: GNU Affero General Public License v3.0 (AGPL-3.0), as in the
upstream project. The upstream LICENSE file is unchanged.

Maintained by rafiix.

Modifications
-------------

The modifications below were made from 2027-01-01 on, based on upstream
release v0.7.3 (commit 13afe834). They live on the branch `kali-toolbox`.

- Kali images: `deploy/kali/`, `docker-compose.kali.yml`,
  `docs/KALI_TOOLBOX.md`. A Kali Linux based per-task worker
  (`artex-worker-kali`) and a Kali MCP image (`artex-mcp-kali`) with
  command-line Kali tools (no GUI, no GPU packages). The MCP image includes:
  - mcp-kali-server, the Kali Linux MCP server, installed from the Kali
    package repository;
  - HexStrike AI (https://github.com/0x4m4/hexstrike-ai), MIT license,
    pinned to a commit and verified by SHA-256.
- SearXNG search: `deploy/searxng/`, `docker-compose.searxng.yml`,
  `docs/SEARXNG_MCP.md`. An MCP server for the owner's own SearXNG, using
  mcp-searxng (https://github.com/ihor-sokoliuk/mcp-searxng) 2.16.0, MIT
  license, vendored as `deploy/searxng/mcp-searxng-2.16.0.tgz`, plus a small
  TCP relay.
- Default LLM setup: `scripts/seed-llm-profiles.sh`, `docs/LLM_DEFAULTS.md`,
  and added notes in `.env.example`.
- Release and images: `.github/workflows/release.yml` publishes the images to
  ghcr.io/rafiix instead of ghcr.io/baarai and has an added `fork-images` job
  that builds the Kali and SearXNG images (scripts
  `scripts/build-fork-images.sh`, `scripts/free-runner-disk.sh`).
  `docker-compose.ghcr.yml` points to the ghcr.io/rafiix images.
  `docker-compose.ghcr-fork.yml`, `deploy/kali/mcp-profiles.ghcr.json`,
  `scripts/pull-fork-images.sh` and `docs/FORK_IMAGES.md` run ARTEX from
  those images.
- Fork notes for contributors and agents: `AGENTS.md`, `CLAUDE.md`, and this
  `NOTICE.md` file (linked from `README.md`).

Third-party components
----------------------

Third-party components keep their own licenses. Packages installed from the
Kali Linux and Debian repositories keep the licenses stated in those
packages; their source is available from the Kali and Debian archives
(http://http.kali.org, https://deb.debian.org and snapshot archives).

Corresponding source
--------------------

The corresponding source for the container images published from this fork
(ghcr.io/rafiix/...) is this repository at the matching tag, for example tag
v0.7.3.1 for images tagged 0.7.3.1.
