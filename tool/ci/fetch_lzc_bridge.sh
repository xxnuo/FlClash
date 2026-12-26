#!/usr/bin/env bash
set -euo pipefail

case "${PLATFORM:-}:${ARCH:-}" in
  android:*) asset="lzc-bridge-android.tar.gz" ;;
  linux:amd64) asset="lzc-bridge-linux-x64.tar.gz" ;;
  linux:arm64) asset="lzc-bridge-linux-arm64.tar.gz" ;;
  windows:amd64) asset="lzc-bridge-windows-x64.tar.gz" ;;
  windows:arm64) asset="lzc-bridge-windows-arm64.tar.gz" ;;
  macos:amd64) asset="lzc-bridge-macos-x64.tar.gz" ;;
  macos:arm64) asset="lzc-bridge-macos-arm64.tar.gz" ;;
  *) echo "::error::Unknown platform/arch ${PLATFORM:-}:${ARCH:-}"; exit 1 ;;
esac

repo="${LZC_BRIDGE_REPO:-$GITHUB_REPOSITORY}"
if [ -z "${GH_TOKEN:-}" ]; then
  echo "::error::GH_TOKEN (secrets.LZC_BRIDGE_TOKEN) is required to download $asset from $repo"
  exit 1
fi

rm -rf .tmp/lzc-bridge/dl .tmp/lzc-bridge/dist
mkdir -p .tmp/lzc-bridge/dl .tmp/lzc-bridge/dist
gh release download "$RELEASE_TAG" -R "$repo" -D .tmp/lzc-bridge/dl -p "$asset" -p SHA256SUMS
(cd .tmp/lzc-bridge/dl && grep "  $asset\$" SHA256SUMS | sha256sum -c -)
tar -xzf ".tmp/lzc-bridge/dl/$asset" -C .tmp/lzc-bridge/dist
rm -rf .tmp/lzc-bridge/dl
dist_path="$(cd .tmp/lzc-bridge/dist && (pwd -W 2>/dev/null || pwd))"
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "LZC_BRIDGE_DIST_DIR=$dist_path" >> "$GITHUB_ENV"
fi
ls -la .tmp/lzc-bridge/dist/*
