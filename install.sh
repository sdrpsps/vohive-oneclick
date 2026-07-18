#!/bin/sh
set -eu

VERSION="1.5.5"
RAW_BASE="${VOHIVE_RAW_BASE:-https://raw.githubusercontent.com/sdrpsps/vohive-oneclick/main}"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd || pwd)

fail() {
  printf '[vohive-online] 错误: %s\n' "$*" >&2
  exit 1
}

download() {
  URL="$1"
  DEST="$2"

  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 2 --connect-timeout 15 "$URL" -o "$DEST" && return 0
  elif command -v wget >/dev/null 2>&1; then
    wget -O "$DEST" "$URL" && return 0
  else
    fail "需要 curl 或 wget"
  fi

  case "$URL" in
    https://raw.githubusercontent.com/*)
      PROXY_URL="https://ghfast.top/${URL}"
      printf '[vohive-online] 直连失败，改用 ghfast.top: %s\n' "$PROXY_URL"
      if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 --connect-timeout 15 "$PROXY_URL" -o "$DEST"
      else
        wget -O "$DEST" "$PROXY_URL"
      fi
      ;;
    *)
      fail "下载失败: ${URL}"
      ;;
  esac
}

[ "$(uname -s)" = "Linux" ] || fail "仅支持 Linux"

case "$(uname -m)" in
  x86_64|amd64) ARCH="amd64" ;;
  aarch64|arm64) ARCH="arm64" ;;
  *) fail "不支持的 CPU 架构: $(uname -m)" ;;
esac

FILE="vohive-offline-v${VERSION}-linux-${ARCH}.run"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [ -f "${SCRIPT_DIR}/${FILE}" ]; then
  INSTALLER="${SCRIPT_DIR}/${FILE}"
else
  INSTALLER="${TMP_DIR}/${FILE}"
  URL="${RAW_BASE}/${FILE}"
  printf '[vohive-online] 下载 %s\n' "$URL"
  download "$URL" "$INSTALLER"
fi

CHECKSUMS="${SCRIPT_DIR}/checksums.txt"
if [ ! -f "$CHECKSUMS" ]; then
  CHECKSUMS="${TMP_DIR}/checksums.txt"
  download "${RAW_BASE}/checksums.txt" "$CHECKSUMS"
fi

EXPECTED=$(awk -v file="$FILE" '$2 == file { print $1 }' "$CHECKSUMS")
[ -n "$EXPECTED" ] || fail "checksums.txt 中没有 ${FILE}"

if command -v sha256sum >/dev/null 2>&1; then
  ACTUAL=$(sha256sum "$INSTALLER" | awk '{print $1}')
else
  ACTUAL=$(shasum -a 256 "$INSTALLER" | awk '{print $1}')
fi
[ "$ACTUAL" = "$EXPECTED" ] || fail "SHA-256 校验失败"

export VOHIVE_INSTALL_DEPS=1
if [ "$(id -u)" -eq 0 ]; then
  sh "$INSTALLER"
elif command -v sudo >/dev/null 2>&1; then
  sudo --preserve-env=VOHIVE_INSTALL_DEPS sh "$INSTALLER"
else
  fail "请使用 root 或 sudo 运行"
fi
