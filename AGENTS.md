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

## Working rules for this fork

- **Scope:** work only in `rafiix/ARTEX`. Never push, open pull requests or
  issues, or publish anything to upstream `BaaRai/ARTEX` or any other repo.
- **`main`:** mirrors an exact upstream release (currently v0.7.3,
  `13afe834`). Update it only by fast-forward to an upstream release tag,
  exactly that release and nothing beyond. Never commit fork changes to
  `main`. Fork work lives on `kali-toolbox` (the default branch).
- **Other branches:** don't touch them unless the owner asks. `main` and
  `kali-toolbox` are protected by rulesets (no deletion, no force-push).
  Never force-push or rewrite history; sync upstream with fast-forward or
  merge.
- **Release flow:** merge the upstream release into `kali-toolbox`, bump the
  `ARTEX_IMAGE_TAG` default in `docker-compose.ghcr.yml` (and
  `docker-compose.ghcr-fork.yml`) to the fork version, and test. Then the
  owner tags `vX.Y.Z.N` (for example `v0.7.3.1`) on `kali-toolbox`, and
  `release.yml` publishes to `ghcr.io/rafiix`. Agents don't create tags
  unless asked.
- **Keep merges easy:** prefer additive files (`deploy/kali/`,
  `deploy/searxng/`, `docker-compose.*.yml` overrides, `docs/*`, `scripts/`)
  over editing upstream files. Upstream files changed by the fork, keep
  their diffs minimal:
  - `.github/workflows/release.yml` (images to `ghcr.io/rafiix`,
    `fork-images` job, warning-only anonymous-pull checks)
  - `docker-compose.ghcr.yml` (`ghcr.io/rafiix` images, default tag)
  - `.env.example` (added notes only)
  - `AGENTS.md` and `CLAUDE.md` (fork notes)
- **Supply chain:** pin base images by digest, GitHub Actions by full commit
  SHA, and verify downloaded tarballs and binaries by checksum. Use
  `npm ci --ignore-scripts`. No `curl | sh`.
- **Security posture:** don't weaken the sandbox (`ARTEX_SANDBOX=required`,
  uid 10001, read-only rootfs, CapDrop ALL, no-new-privileges, internal
  network + egress proxy). Minimize internet access. The LLM comes from an
  external Ollama server and search from the owner's own SearXNG. Never
  hardcode IPs or hosts (use placeholders or `.env`), and keep secrets out of
  the repo.
- **Kali images:** non-GPU and non-GUI packages only; published for amd64
  only.

## License and notices

- Keep `LICENSE` and the upstream copyright notices intact.
- Update `NOTICE.md` (the list of modifications and the date) whenever fork
  changes touch upstream files or add components.
- New third-party components must be compatible with AGPL-3.0, and their
  license must be recorded in `NOTICE.md`.
