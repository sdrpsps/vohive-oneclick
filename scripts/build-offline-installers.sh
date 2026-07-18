#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ "$#" -ne 2 ]]; then
  printf '用法: %s <amd64二进制> <arm64二进制>\n' "$0" >&2
  exit 2
fi

AMD64_BIN="$1"
ARM64_BIN="$2"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT INT TERM

hash() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

build() {
  local arch="$1" binary="$2"
  local dir="${WORK}/${arch}/vohive-offline"
  local output="${ROOT}/vohive-offline-v1.5.5-linux-${arch}.run"

  mkdir -p "$dir"
  cp "$binary" "${dir}/vohive"
  cp "${ROOT}/uninstall.sh" "${dir}/uninstall.sh"
  cp "${ROOT}/packaging/install-offline.sh" "${dir}/install.sh"
  cp "${ROOT}/packaging/config.default.yaml" "${dir}/config.default.yaml"
  cp "${ROOT}/packaging/vohive.service" "${dir}/vohive.service"
  cp "${ROOT}/packaging/mcc-mnc-table.json" "${dir}/mcc-mnc-table.json"
  printf '%s\n' "$arch" > "${dir}/ARCH"
  chmod 0755 "${dir}/vohive" "${dir}/install.sh" "${dir}/uninstall.sh"

  {
    for file in vohive install.sh uninstall.sh config.default.yaml vohive.service mcc-mnc-table.json ARCH; do
      printf '%s  %s\n' "$(hash "${dir}/${file}")" "$file"
    done
  } > "${dir}/SHA256SUMS"

  command -v xattr >/dev/null 2>&1 && xattr -cr "$dir"
  cp "${ROOT}/packaging/self-extract.sh" "$output"
  COPYFILE_DISABLE=1 tar --no-xattrs -czf "${WORK}/${arch}.tar.gz" -C "${WORK}/${arch}" vohive-offline
  cat "${WORK}/${arch}.tar.gz" >> "$output"
  chmod 0755 "$output"
}

file "$AMD64_BIN" | grep -Eq 'x86-64|x86_64' || { echo "amd64 二进制架构错误" >&2; exit 1; }
file "$ARM64_BIN" | grep -Eq 'ARM aarch64|aarch64' || { echo "arm64 二进制架构错误" >&2; exit 1; }

build amd64 "$AMD64_BIN"
build arm64 "$ARM64_BIN"

{
  for file in "${ROOT}"/vohive-offline-v1.5.5-linux-*.run; do
    printf '%s  %s\n' "$(hash "$file")" "$(basename "$file")"
  done
} > "${ROOT}/checksums.txt"
cat "${ROOT}/checksums.txt"
