#!/usr/bin/env bash
# kali-toolbox: free disk space on a GitHub-hosted runner before building the
# large Kali images (about 7 GB each). Removes preinstalled toolchains that the
# Docker builds do not use.
set -uo pipefail
echo "--- disk before"
df -h /
sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /usr/local/.ghcup \
  /usr/local/share/boost /usr/share/swift /opt/hostedtoolcache 2>/dev/null
sudo docker image prune -af >/dev/null 2>&1 || true
sudo apt-get clean || true
echo "--- disk after"
df -h /
