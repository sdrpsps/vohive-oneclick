#!/bin/bash
set -euo pipefail

VOHIVE_DIR="/opt/vohive"
BIN_PATH="${VOHIVE_DIR}/bin/vohive"
CONFIG_PATH="${VOHIVE_DIR}/config/config.yaml"
DATA_DIR="${VOHIVE_DIR}/data"
SERVICE_PATH="/etc/systemd/system/vohive.service"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log() {
  printf '[vohive-install] %s\n' "$*"
}

fail() {
  printf '[vohive-install] 错误: %s\n' "$*" >&2
  exit 1
}

[[ "$(uname -s)" == "Linux" ]] || fail "离线安装包只能在 Linux 上运行"
[[ "${EUID}" -eq 0 ]] || fail "请使用 root 权限运行：sudo bash install.sh"

case "$(uname -m)" in
  x86_64|amd64) HOST_ARCH="amd64" ;;
  aarch64|arm64) HOST_ARCH="arm64" ;;
  *) fail "不支持的 CPU 架构: $(uname -m)" ;;
esac

[[ -f "${SCRIPT_DIR}/ARCH" ]] || fail "安装包缺少 ARCH"
PACKAGE_ARCH="$(tr -d '[:space:]' < "${SCRIPT_DIR}/ARCH")"
[[ "${PACKAGE_ARCH}" == "${HOST_ARCH}" ]] || fail "安装包架构为 ${PACKAGE_ARCH}，当前系统为 ${HOST_ARCH}"

for asset in vohive uninstall.sh mcc-mnc-table.json config.default.yaml vohive.service SHA256SUMS; do
  [[ -f "${SCRIPT_DIR}/${asset}" ]] || fail "安装包缺少 ${asset}"
done

if command -v sha256sum >/dev/null 2>&1; then
  (cd "${SCRIPT_DIR}" && sha256sum -c SHA256SUMS)
else
  fail "缺少 sha256sum，无法校验离线包内文件"
fi

if [[ "${VOHIVE_INSTALL_DEPS:-0}" == "1" ]]; then
  log "安装系统依赖: socat usbutils pciutils"
  if command -v apt-get >/dev/null 2>&1; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq socat usbutils pciutils
  elif command -v dnf >/dev/null 2>&1; then
    dnf install -y -q socat usbutils pciutils
  elif command -v yum >/dev/null 2>&1; then
    yum install -y -q socat usbutils pciutils
  else
    fail "未识别包管理器；请手动安装 socat、usbutils、pciutils"
  fi
else
  missing=()
  for command_name in socat lsusb lspci; do
    command -v "${command_name}" >/dev/null 2>&1 || missing+=("${command_name}")
  done
  if (( ${#missing[@]} )); then
    log "离线模式不访问软件源；未发现可选工具: ${missing[*]}"
  fi
fi

command -v systemctl >/dev/null 2>&1 || fail "未检测到 systemd；当前安装器仅支持 systemd Linux"

install -d -m 0755 "${VOHIVE_DIR}/bin" "${VOHIVE_DIR}/config" "${DATA_DIR}" "${VOHIVE_DIR}/logs"

if [[ -f "${BIN_PATH}" ]]; then
  log "备份已有二进制到 ${BIN_PATH}.bak"
  cp -f "${BIN_PATH}" "${BIN_PATH}.bak"
fi

install -m 0755 "${SCRIPT_DIR}/vohive" "${BIN_PATH}"
install -m 0755 "${SCRIPT_DIR}/uninstall.sh" "${VOHIVE_DIR}/uninstall.sh"
install -m 0644 "${SCRIPT_DIR}/mcc-mnc-table.json" "${DATA_DIR}/mcc-mnc-table.json"

if [[ ! -f "${CONFIG_PATH}" ]]; then
  install -m 0600 "${SCRIPT_DIR}/config.default.yaml" "${CONFIG_PATH}"
  log "已创建默认配置；Web 初始账号为 admin / admin，请登录后立即修改"
else
  log "保留已有配置 ${CONFIG_PATH}"
fi

install -m 0644 "${SCRIPT_DIR}/vohive.service" "${SERVICE_PATH}"
systemctl daemon-reload
systemctl enable vohive.service >/dev/null

if ! systemctl restart vohive.service; then
  if [[ -f "${BIN_PATH}.bak" ]]; then
    cp -f "${BIN_PATH}.bak" "${BIN_PATH}"
    systemctl restart vohive.service || true
  fi
  fail "服务启动失败；已尝试恢复旧二进制，请运行 journalctl -u vohive -n 100 --no-pager 查看日志"
fi

sleep 2
if ! systemctl is-active --quiet vohive.service; then
  [[ -f "${BIN_PATH}.bak" ]] && cp -f "${BIN_PATH}.bak" "${BIN_PATH}"
  systemctl restart vohive.service || true
  fail "服务未保持运行；已尝试恢复旧二进制，请检查 journalctl -u vohive"
fi

IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
log "VoHive ${PACKAGE_ARCH} 已安装并启动"
log "后台地址: http://${IP:-127.0.0.1}:7575"
log "默认账号: admin / admin"
log "服务日志: journalctl -u vohive -f"
