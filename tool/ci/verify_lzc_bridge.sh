#!/usr/bin/env bash
set -euo pipefail

case "${PLATFORM:-}" in
  android)
    for apk in dist/*.apk; do
      list="$(unzip -l "$apk")"
      grep -q 'liblzc_bridge\.so' <<< "$list" || { echo "::error::Missing liblzc_bridge.so in $apk"; exit 1; }
    done
    ;;
  linux)
    binary_name="${LINUX_BINARY_NAME:-lfc}"
    list="$(dpkg-deb -c dist/*.deb)"
    grep -q "/opt/${binary_name}/lzc-bridge\$" <<< "$list" || { echo "::error::Missing lzc-bridge in deb"; exit 1; }
    ;;
  windows)
    pwsh -NoProfile -Command '
      Add-Type -AssemblyName System.IO.Compression.FileSystem
      $zip = Get-Item dist/*-portable.zip
      $archive = [System.IO.Compression.ZipFile]::OpenRead($zip.FullName)
      $found = $archive.Entries | Where-Object { $_.FullName -eq "lzc-bridge.exe" }
      $archive.Dispose()
      if (-not $found) { Write-Error "Missing lzc-bridge.exe in $($zip.Name)"; exit 1 }
    '
    ;;
  macos)
    mount_dir="${RUNNER_TEMP:-.tmp}/dmg-check"
    mkdir -p "$mount_dir"
    hdiutil attach -nobrowse -readonly -mountpoint "$mount_dir" dist/*.dmg
    trap 'hdiutil detach "$mount_dir" -quiet || true' EXIT
    test -x "$mount_dir"/*.app/Contents/MacOS/lzc-bridge || { echo "::error::Missing lzc-bridge in dmg"; exit 1; }
    ;;
  *)
    echo "::error::Unknown platform ${PLATFORM:-}"
    exit 1
    ;;
esac
