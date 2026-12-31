# CamRecovery15 — macOS Apple Silicon 独立构建

基于 [happyfrog2026/alpha-recovery-tools](https://github.com/happyfrog2026/alpha-recovery-tools) **v0.5.4** 源码编译的 macOS Apple Silicon 桌面应用，包含可复现的构建脚本，以及发布在 [Releases](../../releases) 的已签名 DMG。

- 适用机型：Apple Silicon Mac，macOS 13.0+
- 上游版本：v0.5.4（commit `d2aa1fa`）
- 许可：沿用上游 [PolyForm Noncommercial License 1.0.0](LICENSE)，第三方组件见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## 下载安装

从 [Releases](../../releases) 下载 `CamRecovery15-v0.5.4-macOS-arm64.dmg`，双击挂载后把 `CamRecovery15.app` 拖到「应用程序」。

DMG 为本地 ad-hoc 签名（无 Apple Developer 证书）。若首次打开被 Gatekeeper 拦截，在「访达」中右键应用 → 「打开」即可。

## 这个仓库包含什么

| 文件 | 用途 |
| --- | --- |
| `build_mac_app.sh` | 从上游源码编译 SwiftUI 前端、嵌入 Python 运行时与固件资源，组装 `.app` |
| `package_dmg.sh` | 调用构建脚本并生成带 `/Applications` 快捷方式的压缩 DMG |
| `download_dmg_parallel.sh` | 官方 DMG 下载慢时的分段并行下载辅助脚本 |
| `LICENSE` / `THIRD_PARTY_NOTICES.md` | 上游许可与第三方声明 |

DMG 二进制不放入 Git（超过 GitHub 100 MB 单文件限制），而是作为 Release 附件提供。

## 从源码重新构建

前置条件：

1. macOS 13+ / Apple Silicon，安装 Xcode Command Line Tools：
   `xcode-select --install`
2. Python 3.13（含 `Pillow` 用于生成图标）与 pyusb 运行依赖：
   ```sh
   git clone --recursive https://github.com/happyfrog2026/alpha-recovery-tools.git
   cd alpha-recovery-tools
   python3 -m venv .venv
   .venv/bin/python -m pip install -r requirements-runtime.txt -r requirements-resources.txt
   ```
3. libusb 1.0 动态库（`libusb-1.0.0.dylib`），可从 [libusb 1.0.27](https://github.com/libusb/libusb/releases/download/v1.0.27/libusb-1.0.27.tar.bz2) 源码编译：
   `./configure --disable-static && make && make install`
4. 相机固件资源：上游公开源码**不含** Sony 官方 `BODYDATA.DAT` 提取出的 initrd / NOR / RAM payload。本构建使用官方 v0.5.3 DMG 内已打包的同版本资源（v0.5.3 → v0.5.4 仅 `transport.py` 与版本号变更，资源定义一致）。挂载官方 DMG 后运行：
   ```sh
   hdiutil attach CamRecovery15-macOS-arm64-v0.5.3.dmg
   ```
   若自行准备固件资源，请按上游 [docs/resources.md](https://github.com/happyfrog2026/alpha-recovery-tools/blob/main/docs/resources.md) 用官方 DAT 执行 `tools/prepare_resources.py --check`。

在本仓库目录与 `alpha-recovery-tools/` 同级时：

```sh
./build_mac_app.sh    # 生成 CamRecovery15-v0.5.4-macOS-arm64.app
./package_dmg.sh      # 生成 CamRecovery15-v0.5.4-macOS-arm64.dmg
```

可通过环境变量覆盖路径：`CAMRECOVERY_WORKSPACE`、`CAMRECOVERY_REPO`、`CAMRECOVERY_PYTHON_PREFIX`、`CAMRECOVERY_LIBUSB`、`CAMRECOVERY_OFFICIAL_INTERNAL`。

## 验证

- 上游离线测试：`PYTHONPATH=tests:. .venv/bin/python -m unittest discover -s tests` → 527 项通过（59 项因无真机 P1 样本跳过）
- `UPSTREAMS.json` 中 4 个固定二进制 SHA-256 全部匹配
- `codesign --verify --deep --strict`、`hdiutil verify` 通过
- 内置 worker 的 `sd_models` 与 `prepare / board_install` 请求均正常返回

## 重要提醒

这是相机维修/恢复工具，需要 RP2040 Multi 转接板与两条数据 USB 线。操作前请阅读上游 README，并**优先对相机做完整备份**；新机型的实验性支持仍需真机验证。我没有进行实机相机测试，使用该软件的风险由使用者自行承担。
