#!/bin/sh
set -eu

PAYLOAD_LINE=$(awk '/^__VOHIVE_PAYLOAD__$/ { print NR + 1; exit }' "$0")
[ -n "$PAYLOAD_LINE" ] || { echo "安装包损坏：找不到 payload" >&2; exit 1; }

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM
tail -n +"$PAYLOAD_LINE" "$0" | tar -xzf - -C "$TMP_DIR"
bash "${TMP_DIR}/vohive-offline/install.sh"
exit $?

__VOHIVE_PAYLOAD__
