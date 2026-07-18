# vohive-oneclick

VoHive `v1.5.5` 的 Linux 安装仓库，支持：

- amd64 / x86_64
- arm64 / aarch64
- 在线一键安装
- 完全离线一键安装

目标系统需要使用 systemd，推荐 Ubuntu、Debian、Rocky Linux 等常见 Linux 发行版。VoHive 后台默认端口为 `7575`，初始账号为 `admin / admin`。

[在线一键安装](#在线一键安装) ｜ [离线一键安装](#离线一键安装) ｜ [安装结果与维护](#安装结果与维护) ｜ [重新生成离线安装器](#重新生成离线安装器) ｜ [附录A：VID/PID 修改](#附录-a修改大疆-4g-模块-vidpid) ｜ [License](#license)

## 在线一键安装

在 Linux 中执行：

```bash
curl -fsSL https://raw.githubusercontent.com/sdrpsps/vohive-oneclick/main/install.sh | sudo sh
```

如果无法直连 GitHub，可以给第一条地址加上 `ghfast.top` 前缀：

```bash
curl -fsSL https://ghfast.top/https://raw.githubusercontent.com/sdrpsps/vohive-oneclick/main/install.sh \
  | sudo env VOHIVE_RAW_BASE=https://ghfast.top/https://raw.githubusercontent.com/sdrpsps/vohive-oneclick/main sh
```

脚本会自动：

1. 识别 amd64 或 arm64；
2. 下载对应的自解压安装器和 `checksums.txt`；
3. 校验 SHA-256；
4. 安装 `socat`、`usbutils`、`pciutils`；
5. 安装并启动 `vohive.service`。

## 离线一键安装

离线安装器已经包含 VoHive 二进制、默认配置、MCC/MNC 表和 systemd 服务文件，执行时不会访问网络。

根据目标机器架构，准备其中一个文件：

- `vohive-offline-v1.5.5-linux-amd64.run`
- `vohive-offline-v1.5.5-linux-arm64.run`

建议同时下载 `checksums.txt` 并在传输前后校验：

```bash
sha256sum -c checksums.txt --ignore-missing
```

把对应 `.run` 文件复制到离线 Linux 后，只需一条命令：

```bash
sudo sh ./vohive-offline-v1.5.5-linux-arm64.run
```

amd64 机器将文件名替换为 `vohive-offline-v1.5.5-linux-amd64.run`。安装器会拒绝错误架构，并再次校验包内所有文件。

离线模式不会调用软件源。如果系统缺少 `socat`、`lsusb` 或 `lspci`，安装器会提示；请提前通过系统安装介质准备 `socat`、`usbutils`、`pciutils`。

## 安装结果与维护

| 内容          | 路径                                 |
| ------------- | ------------------------------------ |
| VoHive 二进制 | `/opt/vohive/bin/vohive`             |
| 配置          | `/opt/vohive/config/config.yaml`     |
| 数据          | `/opt/vohive/data/`                  |
| 日志          | `/opt/vohive/logs/`                  |
| 卸载脚本      | `/opt/vohive/uninstall.sh`           |
| systemd unit  | `/etc/systemd/system/vohive.service` |

访问后台：

```text
http://<Linux-IP>:7575
```

首次登录后请立即修改默认密码 `admin`。

常用命令：

```bash
sudo systemctl status vohive
sudo systemctl restart vohive
sudo journalctl -u vohive -f
```

重新执行在线或离线安装器即可更新。安装器会保留现有 `config.yaml`，并把旧二进制备份为 `/opt/vohive/bin/vohive.bak`。

交互卸载会询问是否同时清空配置、数据和日志，直接回车默认为保留：

```bash
sudo /opt/vohive/uninstall.sh
```

完全卸载并删除所有配置和数据：

```bash
sudo /opt/vohive/uninstall.sh --purge
```

自动化卸载并明确保留数据：

```bash
sudo /opt/vohive/uninstall.sh --keep-data
```

也可以直接在线执行卸载脚本：

```bash
curl -fsSL https://raw.githubusercontent.com/sdrpsps/vohive-oneclick/main/uninstall.sh | sudo sh -s -- --keep-data
```

## 重新生成离线安装器

准备 amd64 和 arm64 两个 `v1.5.5` 二进制，然后显式传给构建脚本：

```bash
./scripts/build-offline-installers.sh \
  /path/to/vohive_v1.5.5_linux_amd64 \
  /path/to/vohive_v1.5.5_linux_arm64
```

脚本会检查 ELF 架构，生成两个 `.run` 文件，并更新 `checksums.txt`。

## 附录 A：修改大疆 4G 模块 VID/PID

大疆一代 4G 模块本质为 Quectel EG25-G，但默认 USB VID/PID 是 `2ca3:4006`。下面的 AT 指令会把模块永久修改为 Quectel EC25 的 `2c7c:0125`。

> 修改写入模块 NV，断电后仍然有效。操作前请确认设备确实是对应型号，并保持供电稳定。

### A.1 确认 USB 设备

```bash
lsusb
```

应能看到 `2ca3:4006`。如果缺少 `lsusb`：

```bash
sudo apt-get update
sudo apt-get install -y usbutils socat
```

### A.2 临时绑定 option 串口驱动

```bash
sudo modprobe option
echo 2ca3 4006 | sudo tee /sys/bus/usb-serial/drivers/option1/new_id
ls -l /dev/ttyUSB*
```

通常会出现多个串口，AT 指令口一般是 `/dev/ttyUSB2`。

### A.3 修改 VID/PID

```bash
echo 'AT+QCFG="usbcfg",0x2C7C,0x0125,1,1,1,1,1,0,0' | sudo socat - /dev/ttyUSB2,crnl
```

正常情况下会返回 `OK`。然后软重启模块：

```bash
echo 'AT+CFUN=1,1' | sudo socat - /dev/ttyUSB2,crnl
```

等待数秒后重新检查：

```bash
lsusb
```

应显示类似：

```text
2c7c:0125 Quectel Wireless Solutions Co., Ltd. EC25 LTE modem
```

如果模块通过 UTM、VMware 或其他虚拟机直通，软重启会导致 USB 重新枚举。VID/PID 改变后，需要把直通规则重新绑定到 `2c7c:0125`，或者绑定到物理 USB 端口。

## License

安装脚本和文档可按本仓库许可证使用。VoHive 二进制的版权和许可归其原作者；重新分发或商用前请自行确认上游授权。
