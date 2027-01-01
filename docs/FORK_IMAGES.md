# Prebuilt images of this fork on GHCR (branch `kali-toolbox`)

This is the `rafiix/ARTEX` fork. Its release workflow
`.github/workflows/release.yml` is the upstream release workflow, adapted to
the fork: pushing a version tag such as `v0.7.3.1` builds the binaries, creates
the GitHub Release in `rafiix/ARTEX`, and publishes the container images to
this fork's GitHub Container Registry, `ghcr.io/rafiix/...`. Nothing is pushed
to the upstream project or to `ghcr.io/baarai`.

Changes against the upstream workflow:

- The sandbox images (`artex-runner`, `artex-worker`, `artex-egress-proxy`,
  `artex-jepa`) are published to `ghcr.io/<owner>/...`, where `<owner>` is the
  repository owner in lowercase (`rafiix`). The panel image already used
  `ghcr.io/<owner>/<repo>`.
- The check that `docker-compose.ghcr.yml` pins the tag's version looks for the
  `ghcr.io/<owner>/artex...` references.
- A new job, `fork-images`, builds the Kali and SearXNG images of this branch
  for linux/amd64 (the Kali images are about 7 GB each) and publishes them on a
  tag push. It builds the stock worker and MCP runtime first and builds the
  Kali images on top of them. It does not push the stock images, which the
  other jobs publish as multi-arch images.
- The "image pulls anonymously" checks only warn instead of failing, because
  new GHCR packages are private and may stay private (see below).

`docker-compose.ghcr.yml` points to `ghcr.io/rafiix/...` and defaults to
`ARTEX_IMAGE_TAG` `0.7.3.1`.

## Publish a version

From the `kali-toolbox` branch, after the changes are committed and pushed:

```sh
git checkout kali-toolbox
git pull
git tag v0.7.3.1
git push origin v0.7.3.1
```

Then open the **Actions** tab of `rafiix/ARTEX` and watch the `release` run.
The Kali images are large, so a run takes a while. Before the next version,
update the `ARTEX_IMAGE_TAG:-...` defaults in `docker-compose.ghcr.yml` and
`docker-compose.ghcr-fork.yml` to that version; otherwise the pin check fails
and nothing is built.

A manual run (Actions, `release`, **Run workflow**) builds and tests
everything, including the Kali and SearXNG images, but creates no release and
pushes no image.

Images and their tags (linux/amd64 for the Kali and SearXNG images; the stock
images are linux/amd64 and linux/arm64 as upstream):

| Image | What it is |
|---|---|
| `ghcr.io/rafiix/artex` | panel |
| `ghcr.io/rafiix/artex-runner` | sandbox runner |
| `ghcr.io/rafiix/artex-worker` | stock per-task worker |
| `ghcr.io/rafiix/artex-egress-proxy` | per-task egress proxy |
| `ghcr.io/rafiix/artex-jepa` | optional world-model sidecar |
| `ghcr.io/rafiix/artex-mcp-runtime` | base runtime for stdio MCP images |
| `ghcr.io/rafiix/artex-worker-kali` | Kali worker (used by default below) |
| `ghcr.io/rafiix/artex-mcp-kali` | Kali MCP image (`kali`, `hexstrike` profiles) |
| `ghcr.io/rafiix/artex-mcp-searxng` | mcp-searxng over HTTP |
| `ghcr.io/rafiix/artex-searxng-relay` | relay to your SearXNG |

Tags: the version without `v` (`0.7.3.1`), the git tag (`v0.7.3.1`), `latest`,
and for the `fork-images` images also `sha-<commit>`.

## Package visibility and login

New GHCR packages are **private**, even when the repository is public. Either:

- log in before pulling, with a personal access token (classic) that has the
  `read:packages` scope:

  ```sh
  docker login ghcr.io -u rafiix
  ```

  (paste the token as the password), or
- make each package public: GitHub, your profile, **Packages**, open the
  package, **Package settings**, **Change visibility**, **Public**. After that
  anyone can pull without logging in.

The packages only exist after the first successful tag run, so the visibility
can only be changed after that.

## Run from the published images

You need a checkout of `kali-toolbox` (for the compose files,
`deploy/kali/mcp-profiles.ghcr.json` and `scripts/pull-fork-images.sh`) and a
`.env` as described in `INSTALL.md`, plus `SEARXNG_UPSTREAM_HOST` from
[SEARXNG_MCP.md](SEARXNG_MCP.md). The version is `ARTEX_IMAGE_TAG` in `.env`
(default `0.7.3.1`).

```sh
scripts/pull-fork-images.sh
docker compose -f docker-compose.ghcr.yml -f docker-compose.ghcr-fork.yml up -d
```

`scripts/pull-fork-images.sh` runs
`docker compose -f docker-compose.ghcr.yml -f docker-compose.ghcr-fork.yml --profile build-only pull`
and then tags the Kali MCP image as `artex-mcp-kali:local`, because the runner
starts MCP containers by the image name in its profiles file and does not pull
images by itself. Run it again after changing `ARTEX_IMAGE_TAG`.

`docker-compose.ghcr-fork.yml` is an overlay on `docker-compose.ghcr.yml`. It
uses the Kali worker as `ARTEX_WORKER_IMAGE`, mounts
`deploy/kali/mcp-profiles.ghcr.json` (same profiles as
`deploy/kali/mcp-profiles.json`, image `artex-mcp-kali:local`), and adds the
SearXNG MCP server and relay from `docker-compose.searxng.yml`. Without the
overlay, `docker-compose.ghcr.yml` runs the stock worker from
`ghcr.io/rafiix/artex-worker`. Do not combine the overlay with
`docker-compose.kali.yml` or `docker-compose.searxng.yml`, which are for local
builds.

After the first start, register the MCP servers as described in
[KALI_TOOLBOX.md](KALI_TOOLBOX.md) and [SEARXNG_MCP.md](SEARXNG_MCP.md), and set
up the default LLM profiles with `scripts/seed-llm-profiles.sh`
([LLM_DEFAULTS.md](LLM_DEFAULTS.md)).

## Notes

- The optional SecLists package is not included (`KALI_SECLISTS=0`), as in the
  local Kali build.
- When syncing from upstream `BaaRai/ARTEX`, keep these fork changes; see
  `AGENTS.md`.
