#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT INT TERM

hash_check() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c "$1"
  else
    shasum -a 256 -c "$1"
  fi
}

(cd "$ROOT" && hash_check checksums.txt)
sh -n "${ROOT}/install.sh" "${ROOT}/uninstall.sh" "${ROOT}/packaging/self-extract.sh"
bash -n "${ROOT}/packaging/install-offline.sh" "${ROOT}/scripts/build-offline-installers.sh"
sh "${ROOT}/uninstall.sh" --help >/dev/null
if sh "${ROOT}/uninstall.sh" --invalid >/dev/null 2>&1; then
  echo "uninstall.sh accepted an invalid argument" >&2
  exit 1
fi

for arch in amd64 arm64; do
  installer="${ROOT}/vohive-offline-v1.5.5-linux-${arch}.run"
  line=$(awk '/^__VOHIVE_PAYLOAD__$/ { print NR + 1; exit }' "$installer")
  mkdir -p "${WORK}/${arch}"
  tail -n +"$line" "$installer" | tar -xzf - -C "${WORK}/${arch}"
  package="${WORK}/${arch}/vohive-offline"
  [[ "$(tr -d '[:space:]' < "${package}/ARCH")" == "$arch" ]]
  [[ -x "${package}/uninstall.sh" ]]
  (cd "$package" && hash_check SHA256SUMS)
done

file "${WORK}/amd64/vohive-offline/vohive" | grep -Eq 'x86-64|x86_64'
file "${WORK}/arm64/vohive-offline/vohive" | grep -Eq 'ARM aarch64|aarch64'
echo "installers: OK"
