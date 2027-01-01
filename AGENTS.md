# AGENTS.md

## This repository is the rafiix/ARTEX fork

- Repository: `rafiix/ARTEX`, a fork of `BaaRai/ARTEX` (upstream).
- The default branch is **`kali-toolbox`**. `main` mirrors upstream `main`
  (currently v0.7.3) and is kept clean for syncing.
- **Never push to `BaaRai/ARTEX`** or any other upstream repository: no
  pushes, tags, pull requests, issues, releases or packages there. Work only
  in `rafiix/ARTEX`.

## Fork customizations on `kali-toolbox`

- Kali images: `deploy/kali/`, `docker-compose.kali.yml`,
  `docs/KALI_TOOLBOX.md` (Kali worker `artex-worker-kali`, Kali MCP image
  `artex-mcp-kali` with the Kali MCP server and HexStrike).
- SearXNG search through the owner's own SearXNG: `deploy/searxng/`,
  `docker-compose.searxng.yml`, `docs/SEARXNG_MCP.md`.
- Default LLM setup (DeepSeek V4.1 Flash + MiniMax M3.1 Flash failover):
  `scripts/seed-llm-profiles.sh`, `docs/LLM_DEFAULTS.md`, notes in
  `.env.example`.
- Release images: `.github/workflows/release.yml` publishes images to
  **`ghcr.io/rafiix/...`**, not `ghcr.io/baarai/...`, and has an extra
  `fork-images` job for the Kali and SearXNG images. Its "pulls anonymously"
  checks only warn, because the packages may be private.
- `docker-compose.ghcr.yml` points to the `ghcr.io/rafiix/...` images
  (default `ARTEX_IMAGE_TAG` `0.7.3.1`). `docker-compose.ghcr-fork.yml`,
  `deploy/kali/mcp-profiles.ghcr.json`, `scripts/build-fork-images.sh`,
  `scripts/free-runner-disk.sh`, `scripts/pull-fork-images.sh` and
  `docs/FORK_IMAGES.md` run ARTEX from those images.

## Syncing or merging from upstream

When merging or syncing changes from `BaaRai/ARTEX` `main` into
`kali-toolbox`, **preserve the fork customizations listed above**. If upstream
changes touch the same files (especially `.github/workflows/release.yml`,
`docker-compose.ghcr.yml` and `.env.example`), resolve conflicts in favour of
the fork for these points:

- image references stay `ghcr.io/rafiix/...` (or
  `ghcr.io/${{ github.repository_owner }}/...`), never `ghcr.io/baarai/...`;
- the `fork-images` job and the warning-only anonymous-pull checks stay;
- the Kali, SearXNG and LLM-default additions stay.

Take upstream improvements to those files otherwise. Prefer adding new files
over editing upstream files, so later upstream merges stay small. Do not
rewrite `main`; put fork changes on `kali-toolbox`.
