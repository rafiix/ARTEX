# Kali toolbox (branch `kali-toolbox`)

This branch adds an optional Kali Linux variant of the images in which the agent
runs tools. It does not change the upstream `Dockerfile`, `Dockerfile.worker`,
`Dockerfile.mcp-rea` or `docker-compose.yml`, so upstream changes merge cleanly.

## Which image runs the agent's tools

With `ARTEX_SANDBOX=required` (the default in `docker-compose.yml`) the panel
never runs agent commands. The agent's Bash commands run in a disposable
per-task **worker** container from `artex-worker:local` (`Dockerfile.worker`),
and stdio MCP servers run in separate per-task **MCP** containers whose image an
administrator selects in the runner's MCP profiles file
([MCP-CONTAINERS.md](MCP-CONTAINERS.md)). The Kali variant therefore provides:

| Image | Target | Replaces / used as |
|---|---|---|
| `artex-worker-kali:local` | `worker` | the worker image (`ARTEX_WORKER_IMAGE`) |
| `artex-mcp-kali:local` | `mcp` | image for the `kali` and `hexstrike` stdio MCP profiles |

The panel image (`Dockerfile`) is unchanged. If you run with
`ARTEX_SANDBOX=off`, agent commands and stdio MCP servers run inside the panel
container, which does not get the Kali tools.

## Why a Kali base instead of adding the Kali repository to Debian

The ARTEX images are Debian bookworm. Kali rolling tracks Debian testing/sid
(glibc 2.44 against bookworm's 2.36), so enabling the Kali repository on the
existing images would upgrade the base system under ARTEX's pinned runtime.
Instead, `deploy/kali/Dockerfile` starts from `kalilinux/kali-rolling` (pinned
by digest), installs the Kali packages from Kali's own signed repository, and
copies ARTEX's static Go binaries, wordlists and skills from the stock worker
and MCP runtime images built from the same checkout.

## Build

```sh
# 1. Stock images that the Kali images copy ARTEX binaries from
docker compose --profile build-only build artex-worker
docker build -f Dockerfile.mcp-rea --target runtime -t artex-mcp-runtime:local .

# 2. Kali worker (also builds it through the override)
docker compose -f docker-compose.yml -f docker-compose.kali.yml --profile build-only build artex-worker
# or: docker build -f deploy/kali/Dockerfile --target worker -t artex-worker-kali:local .

# 3. Kali MCP image
docker build -f deploy/kali/Dockerfile --target mcp -t artex-mcp-kali:local .
```

Optional: `--build-arg KALI_SECLISTS=1` also installs `seclists` (about 1.9 GB).

## Run

```sh
docker compose -f docker-compose.yml -f docker-compose.kali.yml up -d
```

The override builds/tags the worker as `artex-worker-kali:local`, sets the
runner's `ARTEX_WORKER_IMAGE` to it, and mounts
`deploy/kali/mcp-profiles.json` into the runner as its MCP profiles file.
Alternatively set `ARTEX_WORKER_IMAGE=artex-worker-kali:local` in `.env`.

## Kali packages

`deploy/kali/packages.txt` lists the packages. It is the union of the direct
dependencies of these Kali metapackages: `kali-tools-top10`,
`kali-tools-information-gathering`, `kali-tools-vulnerability`,
`kali-tools-web`, `kali-tools-database`, `kali-tools-passwords`,
`kali-tools-exploitation`, `kali-tools-sniffing-spoofing`,
`kali-tools-post-exploitation`, `kali-tools-forensics`,
`kali-tools-reverse-engineering`, `kali-tools-fuzzing` and
`kali-tools-windows-resources`, installed with `--no-install-recommends`.

Changes against those metapackages:

- `wireshark` is replaced by `tshark`, and `ettercap-graphical` by
  `ettercap-text-only`.
- GUI applications are left out, because the containers have no display:
  armitage, burpsuite, bytecode-viewer, cutycapt, dirbuster, driftnet,
  edb-debugger, freerdp-x11, gparted, guymager, hydra-gtk, javasnoop, jd-gui,
  johnny, legion, maltego, ollydbg, ophcrack, owasp-mantra-ff, paros,
  rizin-cutter, rz-ghidra, sqlitebrowser, watobo, webscarab, zaproxy, zenmap.
- GPU tools are left out: `kali-tools-gpu` (oclgausscrack, truecrack).
  hashcat stays; it depends on the CPU OpenCL runtime `pocl`, not on a GPU driver.
- Server/service stacks that cannot run in a read-only unprivileged container
  are left out: apache2, default-mysql-server, php-mysql, gvm, xplico.
- shellter, sqldict and veil are left out because they depend on wine (about 1.6 GB).
- `kali-tools-wireless` is not used: its tools need Wi-Fi, Bluetooth, RFID or
  SDR hardware that a container normally does not have. aircrack-ng (from
  top10) plus cowpatty, asleap and pixiewps are included, which crack captured
  handshakes offline. wifi-honey is left out.
- gobuster and feroxbuster are added because the Kali MCP server uses gobuster.
- Desktop metapackages (`kali-desktop-*`) are not used.

Size: the Kali worker is several GB, mostly metasploit-framework, exploitdb,
compiler toolchains pulled in by metasploit and clang, and the Java runtime.
Measured on amd64: stock worker 532 MB, Kali worker 7.17 GB, Kali MCP image 6.83 GB,
Kali base image 125 MB.

## MCP servers

Both are installed in `artex-mcp-kali:local`.

| Profile | Project | Source |
|---|---|---|
| `kali` | Kali Linux MCP server (`mcp-kali-server`, packaged and maintained by Kali) | https://www.kali.org/tools/mcp-kali-server/ , https://github.com/Wh0am123/MCP-Kali-Server |
| `hexstrike` | HexStrike AI | https://github.com/0x4m4/hexstrike-ai (commit `d689933`, SHA-256 verified) |

Both projects split into an HTTP API and a stdio MCP bridge. The wrapper scripts
`deploy/kali/kali-mcp-stdio` and `deploy/kali/hexstrike-mcp-stdio` start the API
on loopback inside the MCP container and run the stdio bridge, which is what
ARTEX's MCP bridge talks to. HexStrike's API listens on all interfaces inside
its container; that container is only on the task's internal network.

After starting, register two stdio MCP servers in the MCP management page named
**kali** and **hexstrike** (the profile name must match), with commands
`/usr/local/bin/kali-mcp-stdio` and `/usr/local/bin/hexstrike-mcp-stdio`, and
bind them to the agents that should use them. In sandbox mode the runner
profile decides the image and command.

Both servers can run arbitrary commands inside their container, so give them
only to agents and tasks where that is intended.

Not included: `cyproxio/mcp-for-security` (archived).

## Limits of the sandbox

Workers and MCP containers run as uid 10001 with a read-only root filesystem,
all capabilities dropped and `no-new-privileges`. Tools that need raw sockets
or packet capture (masscan, SYN scans, sniffers, responder) cannot use those
features; `nmap` on the worker PATH is ARTEX's TCP connect-scan wrapper, and
Kali's nmap is at `/usr/bin/nmap`. Kali ships `/usr/lib/nmap/nmap` and
`fping` with file capabilities, which fail to start under `no-new-privileges`,
so the build removes file capabilities (as the upstream images drop setuid bits).
`/tmp` is a small `noexec` tmpfs, and the
default worker memory limit is 2 GiB (`ARTEX_WORKER_MEMORY_MIB`).

## External Ollama

No model runtime is installed in these images. Point ARTEX at an Ollama server
on another host, for example in `.env`:

```sh
ARTEX_LLM_PROVIDER=ollama
ARTEX_LLM_MODEL=<model name on that server>
ARTEX_LLM_BASE_URL=http://<ollama-host>:11434/v1
# Needed for the UI model list and connection test when the host is private:
ARTEX_LLM_PRIVATE_ENDPOINTS=<ollama-host>:11434
```

The Ollama server must listen on an address the panel can reach
(`OLLAMA_HOST=0.0.0.0` on that server). See also [local-models.md](local-models.md).

Default models of this branch (DeepSeek V4.1 Flash as primary, MiniMax M3.1 Flash
as failover backup) and the seed script: [LLM_DEFAULTS.md](LLM_DEFAULTS.md).

## Web search through your own SearXNG

`docker-compose.searxng.yml` adds the mcp-searxng server (HTTP) and a relay that
forwards only to your SearXNG host. See [SEARXNG_MCP.md](SEARXNG_MCP.md).
