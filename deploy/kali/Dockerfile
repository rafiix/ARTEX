# syntax=docker/dockerfile:1
#
# kali-toolbox variant of ARTEX (branch kali-toolbox). Nothing in the upstream
# Dockerfiles changes; this file only adds images on top of them.
#
#   worker : the per-task sandbox worker (Dockerfile.worker) rebuilt on Kali
#            Linux rolling with most CLI Kali tools. The agent runs its Bash
#            commands here when ARTEX_SANDBOX=required (the Compose default).
#   mcp    : a task-scoped stdio MCP image (docs/MCP-CONTAINERS.md) on the same
#            Kali tool set, with the Kali Linux MCP server (mcp-kali-server) and
#            HexStrike AI installed.
#
# Both targets start from images built from this checkout first:
#   docker compose --profile build-only build artex-worker
#   docker build -f Dockerfile.mcp-rea --target runtime -t artex-mcp-runtime:local .
# See docs/KALI_TOOLBOX.md.

# Stock images whose ARTEX binaries and data are carried over unchanged.
ARG ARTEX_WORKER_IMAGE=artex-worker:local
ARG ARTEX_MCP_RUNTIME_IMAGE=artex-mcp-runtime:local
FROM ${ARTEX_WORKER_IMAGE} AS artex-worker
FROM ${ARTEX_MCP_RUNTIME_IMAGE} AS artex-mcp-runtime

# ------------------------------------------------------------- kali tools ---
# Kali rolling rather than Debian + the Kali repository: the ARTEX images are
# Debian bookworm, and Kali rolling tracks Debian testing/sid (glibc 2.44 vs
# bookworm's 2.36), so installing Kali packages on top of them would replace the
# base system underneath ARTEX's pinned runtime. Starting from Kali and copying
# ARTEX's static Go binaries in keeps both sides intact.
# Pinned by digest (multi-arch index, amd64 + arm64), like the upstream images.
FROM kalilinux/kali-rolling:latest@sha256:c10654b9e937949a5468a3989d541403dc0f51d2fb83d28dda4ab696f1541908 AS kali-tools
ARG TARGETARCH
ARG KALI_SECLISTS=0
COPY deploy/kali/packages.txt /tmp/kali-packages.txt
RUN set -eux; \
    export DEBIAN_FRONTEND=noninteractive; \
    apt-get update; \
    pkgs="$(grep -vE '^[[:space:]]*(#|$)' /tmp/kali-packages.txt | tr '\n' ' ')"; \
    if [ "${KALI_SECLISTS}" = "1" ]; then pkgs="$pkgs seclists"; fi; \
    apt-get install -y --no-install-recommends $pkgs curl procps tmux wget git jq \
      python3 python3-requests ca-certificates; \
    rm -rf /var/lib/apt/lists/* /tmp/kali-packages.txt; \
    rm -rf /usr/share/doc/* /usr/share/man/* /usr/share/locale/*; \
    nmap --version | head -1; \
    test -x /usr/bin/tshark

# ----------------------------------------------------------- kali worker ---
FROM kali-tools AS worker
ARG TARGETARCH
# Same pinned frida client as Dockerfile.worker (keep versions and hashes in sync).
ARG FRIDA_VERSION=17.23.2
ARG FRIDA_TOOLS_VERSION=14.11.0
RUN set -eux; \
    export DEBIAN_FRONTEND=noninteractive; \
    groupadd -g 10001 exec; \
    useradd -u 10001 -g 10001 -d /home/exec -m -s /bin/bash exec; \
    mkdir -p /workspace /home/exec /mnt/extra; \
    chown -R 10001:10001 /workspace /home/exec; \
    chown 0:0 /mnt/extra; \
    chmod 0755 /mnt/extra; \
    apt-get update; \
    apt-get install -y --no-install-recommends python3-pip python3-setuptools python3-wheel python3-venv; \
    printf '%s\n' \
      "frida==${FRIDA_VERSION} --hash=sha256:ea8acf6013d2cba0d6db73d4759fd37998790f92af86d34a3e49965d390960e9 --hash=sha256:c5b6c28f7c8139c88b4139187b5698e22daf2e551435fbad42904a366a36d326 --hash=sha256:d162e70cff5cf753ff7496e2403ba7608273ae7b7b1a34626b6aa1c2bee72444 --hash=sha256:6754641238c0179b3945069fc00dee26ca0e7a8139e5b3eee69c89eb4c7ecedc" \
      "frida-tools==${FRIDA_TOOLS_VERSION} --hash=sha256:b8c772e59502be43b76df9feccadd5d342b5ca325066dd0c2384e63fa88da921" \
      "colorama==0.4.6 --hash=sha256:4f1d9991f5acc0ca119f9d443620b77f9d6b33703e51011c16baf57afb285fc6" \
      "prompt-toolkit==3.0.50 --hash=sha256:9b6427eb19e479d98acff65196a307c555eb567989e6d88ebbb1b509d9779198" \
      "wcwidth==0.2.13 --hash=sha256:3da69048e4540d84af32131829ff948f1e022c1c6bdb8d6102117aac784f6859" \
      "pygments==2.19.1 --hash=sha256:9ea1544ad55cecf4b8242fab6dd35a93bbce657034b0611ee383099054ab6d8c" \
      "websockets==13.1 --hash=sha256:87c6e35319b46b99e168eb98472d6c7d8634ee37750d7693656dc766395df096 --hash=sha256:308e20f22c2c77f3f39caca508e765f8725020b84aa963474e18c59accbf4c02 --hash=sha256:a9a396a6ad26130cdae92ae10c36af09d9bfe6cafe69670fd3b6da9b07b4044f" \
      > /tmp/requirements-frida.txt; \
    python3 -m venv --system-site-packages /opt/frida; \
    /opt/frida/bin/pip install --no-cache-dir --no-build-isolation --require-hashes -r /tmp/requirements-frida.txt; \
    rm -f /tmp/requirements-frida.txt; \
    apt-get purge -y python3-pip python3-wheel; \
    rm -rf /var/lib/apt/lists/*; \
    /opt/frida/bin/python -c 'import frida, frida_tools, sys; assert frida.__version__ == sys.argv[1], frida.__version__' "${FRIDA_VERSION}"; \
    for f in /opt/frida/bin/frida*; do ln -sf "$f" "/usr/local/bin/$(basename "$f")"; done; \
    frida --version

# ARTEX worker binaries, the platform-tools adb client, wordlists and skills,
# copied from the stock worker image built from this checkout.
COPY --from=artex-worker /usr/local/lib/artex-adb /usr/local/lib/artex-adb
COPY --from=artex-worker /usr/local/bin/artex-exec-wrap /usr/local/bin/artex-exec-wrap
# nmap on the worker PATH stays the task-proxy TCP connect scan (cmd/artex-nmap).
# Kali's own nmap is still available as /usr/bin/nmap.
COPY --from=artex-worker /usr/local/bin/nmap /usr/local/bin/nmap
COPY --from=artex-worker /usr/local/bin/artex-adb-relay /usr/local/bin/artex-adb-relay
COPY --from=artex-worker /usr/local/bin/adb /usr/local/bin/adb
COPY --from=artex-worker /usr/local/bin/artex-adb-broker /usr/local/bin/artex-adb-broker
COPY --from=artex-worker /usr/local/bin/artex-android-surface /usr/local/bin/artex-android-surface
COPY --from=artex-worker /usr/local/bin/ffuf /usr/local/bin/ffuf
COPY --from=artex-worker /opt/wordlists /opt/wordlists
COPY --from=artex-worker /app/skills /app/skills
RUN set -eu; \
    chmod 0755 /usr/local/bin/artex-exec-wrap /usr/local/bin/nmap /usr/local/bin/artex-adb-relay \
      /usr/local/bin/adb /usr/local/bin/artex-adb-broker /usr/local/bin/artex-android-surface /usr/local/bin/ffuf; \
    chmod -R a+rX /opt/wordlists /app/skills; \
    arch="$(dpkg --print-architecture)"; \
    for bin in /usr/local/bin/artex-exec-wrap /usr/local/bin/nmap /usr/local/bin/artex-adb-relay \
      /usr/local/bin/artex-adb-broker /usr/local/bin/adb /usr/local/bin/artex-android-surface /usr/local/bin/ffuf; do \
      machine="$(od -An -tx1 -j 18 -N 2 "$bin" | tr -d '[:space:]')"; \
      case "${arch}:${machine}" in \
        amd64:3e00|arm64:b700) ;; \
        *) echo "${bin} architecture mismatch: image is ${arch}, ELF machine is ${machine}" >&2; exit 1 ;; \
      esac; \
    done; \
    python3 -X pycache_prefix=/usr/local/lib/artex-pycache -m compileall -q -j0 \
      $(python3 -c 'import os, sysconfig; dirs = [sysconfig.get_path("stdlib"), sysconfig.get_path("purelib"), sysconfig.get_path("platlib"), "/usr/lib/python3/dist-packages"]; print(" ".join(dict.fromkeys(d for d in dirs if d and os.path.isdir(d))))') || true; \
    find / -xdev -perm /6000 -type f -exec chmod a-s {} +; \
    if ! command -v setcap >/dev/null 2>&1; then apt-get update && apt-get install -y --no-install-recommends libcap2-bin && rm -rf /var/lib/apt/lists/*; fi; \
    getcap -r / 2>/dev/null | awk '{print $1}' | while read -r f; do setcap -r "$f" || true; done; \
    left="$(getcap -r / 2>/dev/null | wc -l)"; echo "files with capabilities left: $left"; test "$left" -eq 0

USER 10001:10001
WORKDIR /workspace
ENV HOME=/home/exec \
    LANG=C.UTF-8 \
    TERM=xterm \
    WORDLISTS_DIR=/opt/wordlists \
    FFUF_WORDLISTS_DIR=/opt/wordlists
ARG ARTEX_VERSION=dev
ARG ARTEX_REVISION=
LABEL org.opencontainers.image.title="ARTEX worker (kali-toolbox)" \
      org.opencontainers.image.version="${ARTEX_VERSION}" \
      org.opencontainers.image.revision="${ARTEX_REVISION}"
CMD ["sleep", "infinity"]

# -------------------------------------------------------------- kali mcp ---
FROM kali-tools AS mcp
ARG TARGETARCH
# HexStrike AI, pinned to a commit and verified by the SHA-256 of GitHub's
# source archive for that commit.
ARG HEXSTRIKE_COMMIT=d689933ff579d839c676c82b231f8e98326c5f04
ARG HEXSTRIKE_SHA256=edc08816ba684e2f2032a3e612c332b5646e00b5cfca98461df74fb8f5a5c8b7
RUN set -eux; \
    export DEBIAN_FRONTEND=noninteractive; \
    groupadd -g 10001 exec; \
    useradd -u 10001 -g 10001 -d /home/exec -m -s /bin/bash exec; \
    mkdir -p /workspace; \
    chown 10001:10001 /workspace; \
    apt-get update; \
    apt-get install -y --no-install-recommends mcp-kali-server python3-flask python3-mcp \
      python3-requests python3-psutil python3-bs4 python3-selenium python3-aiohttp mitmproxy; \
    rm -rf /var/lib/apt/lists/*; \
    curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
      "https://github.com/0x4m4/hexstrike-ai/archive/${HEXSTRIKE_COMMIT}.tar.gz" -o /tmp/hexstrike.tar.gz; \
    echo "${HEXSTRIKE_SHA256}  /tmp/hexstrike.tar.gz" | sha256sum -c -; \
    mkdir -p /opt/hexstrike; \
    tar -xzf /tmp/hexstrike.tar.gz -C /opt/hexstrike --strip-components=1; \
    rm -f /tmp/hexstrike.tar.gz; \
    chmod -R a+rX /opt/hexstrike; \
    python3 -c 'import flask, mcp.server.fastmcp, requests, psutil, bs4, selenium, aiohttp, mitmproxy'

# Bridge, exec wrapper and adb shims required by task-scoped stdio MCP images.
COPY --from=artex-mcp-runtime /usr/local/lib/artex-adb /usr/local/lib/artex-adb
COPY --from=artex-mcp-runtime /usr/local/bin/artex-mcp-bridge /usr/local/bin/artex-mcp-bridge
COPY --from=artex-mcp-runtime /usr/local/bin/artex-exec-wrap /usr/local/bin/artex-exec-wrap
COPY --from=artex-mcp-runtime /usr/local/bin/artex-adb-broker /usr/local/bin/artex-adb-broker
COPY --from=artex-mcp-runtime /usr/local/bin/adb /usr/local/bin/adb
COPY deploy/kali/kali-mcp-stdio /usr/local/bin/kali-mcp-stdio
COPY deploy/kali/hexstrike-mcp-stdio /usr/local/bin/hexstrike-mcp-stdio
RUN set -eu; \
    chmod 0755 /usr/local/bin/artex-mcp-bridge /usr/local/bin/artex-exec-wrap /usr/local/bin/artex-adb-broker \
      /usr/local/bin/adb /usr/local/bin/kali-mcp-stdio /usr/local/bin/hexstrike-mcp-stdio; \
    arch="$(dpkg --print-architecture)"; \
    for bin in /usr/local/bin/artex-mcp-bridge /usr/local/bin/artex-exec-wrap /usr/local/bin/artex-adb-broker /usr/local/bin/adb; do \
      machine="$(od -An -tx1 -j 18 -N 2 "$bin" | tr -d '[:space:]')"; \
      case "${arch}:${machine}" in \
        amd64:3e00|arm64:b700) ;; \
        *) echo "${bin} architecture mismatch: image is ${arch}, ELF machine is ${machine}" >&2; exit 1 ;; \
      esac; \
    done; \
    find / -xdev -perm /6000 -type f -exec chmod a-s {} +; \
    if ! command -v setcap >/dev/null 2>&1; then apt-get update && apt-get install -y --no-install-recommends libcap2-bin && rm -rf /var/lib/apt/lists/*; fi; \
    getcap -r / 2>/dev/null | awk '{print $1}' | while read -r f; do setcap -r "$f" || true; done; \
    left="$(getcap -r / 2>/dev/null | wc -l)"; echo "files with capabilities left: $left"; test "$left" -eq 0

USER 10001:10001
WORKDIR /workspace
ENV HOME=/home/exec \
    LANG=C.UTF-8
LABEL org.opencontainers.image.title="ARTEX MCP runtime (kali-toolbox)"
