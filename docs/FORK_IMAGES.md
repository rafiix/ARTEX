# Prebuilt images of this fork on GHCR (branch `kali-toolbox`)

The workflow `.github/workflows/fork-images.yml` builds the ARTEX images plus
the Kali and SearXNG images of this branch and publishes them to the GitHub
Container Registry of this fork, `ghcr.io/rafiix/...`. It only runs in
`rafiix/ARTEX`; nothing is pushed to the upstream project or to
`ghcr.io/baarai`.

It works like the upstream release workflow: push a version tag with the `v`
prefix, and the images appear in GHCR.

### The upstream `release` workflow also starts

A `v*` tag also starts the upstream `release.yml` in this fork. It is left
unchanged, and for `v0.7.3.1` its run fails without publishing anything:

- Its first job, `verify-release-pins`, checks that `docker-compose.ghcr.yml`
  pins the tag's version. The file pins `0.7.3`, the tag says `0.7.3.1`, so
  this job fails.
- Every other job depends on it, directly or through another job: `frontend`,
  `binaries`, `sandbox-images`, the panel image (`docker`) and `release`
  (which creates the GitHub release). None of them uses `always()`, so they
  are all skipped.

So a failed `release` run next to a successful `fork-images` run is expected
and harmless. This holds as long as `docker-compose.ghcr.yml` pins a different
version than the tag. Do not push a tag equal to that pin (today `v0.7.3`):
then `release.yml` would continue, try to push images to `ghcr.io/baarai`
(which fails without access) and could create a GitHub release in this fork.

## Publish a version

From the `kali-toolbox` branch, after the changes are committed and pushed:

```sh
git checkout kali-toolbox
git pull
git tag v0.7.3.1
git push origin v0.7.3.1
```

Then open the **Actions** tab of `rafiix/ARTEX` and watch the `fork-images`
run. The Kali images are large, so a run takes a while. Accepted tags look like
`v0.7.3.1` or `v0.7.4` (an optional suffix such as `v0.7.3.1-rc1` also works).
Other `v*` tags make the `fork-images` run fail at the tag check.

Each image gets four tags: the version without the `v` (`0.7.3.1`, the same
style as upstream), the full git tag (`v0.7.3.1`), `latest`, and
`sha-<commit>`.

| Image | What it is |
|---|---|
| `ghcr.io/rafiix/artex` | panel |
| `ghcr.io/rafiix/artex-runner` | sandbox runner |
| `ghcr.io/rafiix/artex-worker` | stock per-task worker |
| `ghcr.io/rafiix/artex-egress-proxy` | per-task egress proxy |
| `ghcr.io/rafiix/artex-mcp-runtime` | base runtime for stdio MCP images |
| `ghcr.io/rafiix/artex-worker-kali` | Kali worker (used by default below) |
| `ghcr.io/rafiix/artex-mcp-kali` | Kali MCP image (`kali`, `hexstrike` profiles) |
| `ghcr.io/rafiix/artex-mcp-searxng` | mcp-searxng over HTTP |
| `ghcr.io/rafiix/artex-searxng-relay` | relay to your SearXNG |

All images are **linux/amd64** only.

A manual run (Actions, `fork-images`, **Run workflow**, on `kali-toolbox`)
builds and smoke-tests every image but never logs in to GHCR and pushes
nothing.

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
[SEARXNG_MCP.md](SEARXNG_MCP.md).

The version is `ARTEX_FORK_IMAGE_TAG` in `.env` (default `0.7.3.1`). It is
separate from `ARTEX_IMAGE_TAG`, which the upstream `docker-compose.ghcr.yml`
uses for the `ghcr.io/baarai` images.

```sh
# optional, in .env:
# ARTEX_FORK_IMAGE_TAG=0.7.3.1

scripts/pull-fork-images.sh
docker compose -f docker-compose.ghcr.yml -f docker-compose.ghcr-fork.yml up -d
```

`scripts/pull-fork-images.sh` runs
`docker compose -f docker-compose.ghcr.yml -f docker-compose.ghcr-fork.yml --profile build-only pull`
and then tags the Kali MCP image as `artex-mcp-kali:local`, because the runner
starts MCP containers by the image name in its profiles file and does not pull
images by itself. Run it again after changing `ARTEX_FORK_IMAGE_TAG`.

`docker-compose.ghcr-fork.yml` is an overlay on the upstream
`docker-compose.ghcr.yml`. It points the panel, runner and egress proxy at
`ghcr.io/rafiix`, uses the Kali worker as `ARTEX_WORKER_IMAGE`, mounts
`deploy/kali/mcp-profiles.ghcr.json` (same profiles as
`deploy/kali/mcp-profiles.json`, image `artex-mcp-kali:local`), and adds the
SearXNG MCP server and relay from `docker-compose.searxng.yml`. Do not combine
it with `docker-compose.kali.yml` or `docker-compose.searxng.yml`, which are
for local builds.

After the first start, register the MCP servers as described in
[KALI_TOOLBOX.md](KALI_TOOLBOX.md) and [SEARXNG_MCP.md](SEARXNG_MCP.md), and set
up the default LLM profiles with `scripts/seed-llm-profiles.sh`
([LLM_DEFAULTS.md](LLM_DEFAULTS.md)).

## Notes

- The optional SecLists package is not included (`KALI_SECLISTS=0`), as in the
  local Kali build.
- If a later version changes the default in `docker-compose.ghcr-fork.yml`,
  the tag run prints a warning when the tag and the default differ; set
  `ARTEX_FORK_IMAGE_TAG` to the tag you want.
