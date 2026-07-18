#!/bin/sh
set -eu

VOHIVE_DIR="/opt/vohive"
SERVICE_PATH="/etc/systemd/system/vohive.service"
MODE="ask"

usage() {
  printf '用法: sudo %s [--keep-data|--purge]\n' "$0"
  printf '  无参数       交互选择是否删除配置、数据和日志。\n'
  printf '  --keep-data  保留配置、数据和日志，不询问。\n'
  printf '  --purge      删除整个 /opt/vohive，不询问。\n'
}

case "${1:-}" in
  "") ;;
  --keep-data) MODE="keep" ;;
  --purge) MODE="purge" ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac

[ "$#" -le 1 ] || { usage >&2; exit 2; }
[ "$(id -u)" -eq 0 ] || { echo "错误: 请使用 root 权限运行" >&2; exit 1; }

if [ "$MODE" = "ask" ]; then
  if [ -t 0 ]; then
    printf '是否同时删除 /opt/vohive 中的配置、数据和日志？[y/N] '
    read -r answer
    case "$answer" in
      y|Y|yes|YES|是) MODE="purge" ;;
      *) MODE="keep" ;;
    esac
  else
    MODE="keep"
    echo "非交互执行：默认保留配置、数据和日志。"
  fi
fi

if command -v systemctl >/dev/null 2>&1; then
  systemctl disable --now vohive.service >/dev/null 2>&1 || true
fi

rm -f "$SERVICE_PATH"

if command -v systemctl >/dev/null 2>&1; then
  systemctl daemon-reload
  systemctl reset-failed vohive.service >/dev/null 2>&1 || true
fi

if [ "$MODE" = "purge" ]; then
  rm -rf "$VOHIVE_DIR"
  echo "VoHive 已完全卸载，配置和数据已删除。"
else
  rm -f "${VOHIVE_DIR}/bin/vohive" "${VOHIVE_DIR}/bin/vohive.bak" "${VOHIVE_DIR}/uninstall.sh"
  rmdir "${VOHIVE_DIR}/bin" >/dev/null 2>&1 || true
  echo "VoHive 已卸载；配置、数据和日志保留在 ${VOHIVE_DIR}。"
  echo "如需全部删除，请重新运行并选择 y，或添加 --purge。"
fi
