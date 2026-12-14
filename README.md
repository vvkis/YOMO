<div align="center">
<img src="docs/assets/icon.png" width="88" alt="YOMO">

# YOMO

**一个菜单栏图标，查看 Mac 状态、切换设备、管理剪贴板。**

[下载 v1.7.3 通用版](https://github.com/vvkis/YOMO/releases/download/v1.7.3/YOMO-v1.7.3.dmg) · [发行说明](https://github.com/vvkis/YOMO/releases/tag/v1.7.3) · [English](README_EN.md)

macOS 14 及以上 · Apple Silicon 和 Intel · Swift / SwiftUI · [MIT](LICENSE)

</div>

YOMO 把电量、Wi-Fi 和网速放在菜单栏里。点击图标打开浮窗，常用操作就在卡片上。需要调整模块、查看进程或管理启动项时，打开「控制台」。

<p align="center">
<img src="docs/screenshots/popover-overview.png" width="30%" alt="菜单栏浮窗">
<img src="docs/screenshots/console-dashboard.png" width="64%" alt="控制台模块总览">
</p>

## 安装与升级

1. 下载 [YOMO-v1.7.3.dmg](https://github.com/vvkis/YOMO/releases/download/v1.7.3/YOMO-v1.7.3.dmg)。已安装旧版的用户可在「外观与样式」中点击「检查更新」。
2. 手动安装时，先退出正在运行的 YOMO。打开 DMG，将 YOMO 拖入「应用程序」。升级时选择「替换」，无需删除偏好设置。
3. 启动 YOMO，点击菜单栏图标。选择「排版」拖动卡片，点击右上角数字调整宽度。通过「外观与样式」选择图标、刷新频率和开机启动选项。

> 发布包使用本地临时签名，未经 Apple 公证。请核对下载来源。若 macOS 阻止启动，可按下文从源码构建。可用 `shasum -a 256 YOMO-v1.7.3.dmg` 对照[校验文件](https://github.com/vvkis/YOMO/releases/download/v1.7.3/SHA256SUMS.txt)检查文件完整性。校验值不能单独证明发布者身份。

## v1.7.3 的变化

- 修复从排版界面进入「外观与样式」时可能卡死的问题，返回后可继续排版。图标预览改用透明背景，开关与说明对齐。
- 蓝牙设备断开后隐藏旧电量。连接后仅展示 macOS 提供的读数，缺失项不会显示为 0%。蓝牙连接状态与当前声音输出分开显示。
- 收窄缓存清理范围，在执行清理、修改启动项和自动粘贴前重新检查目标。应用内升级增加校验和失败回退。

## 功能与用法

| 模块 | 常用操作 |
| --- | --- |
| [系统状态](docs/screenshots/popover-telemetry.png) | 查看 CPU、内存、磁盘、进程与监听端口。在[四种徽章](docs/screenshots/badge-styles.png)中选择菜单栏显示方式。 |
| [蓝牙与音频](docs/screenshots/popover-audio.png) | 连接已配对设备，查看 AirPods 左耳、右耳和充电盒电量，独立切换输出设备和麦克风。 |
| [显示器](docs/screenshots/popover-display.png) | 按显示器筛选 HiDPI 模式，切换分辨率与刷新率。可用选项取决于设备与连接方式。 |
| [防休眠](docs/screenshots/popover-keepawake.png) | 下载大文件或演示时开启定时防休眠。 |
| [滚轮翻转](docs/screenshots/popover-scroll.png) | 分别设置水平、垂直方向，可只对鼠标生效。 |
| [历史剪贴板](docs/screenshots/popover-clipboard.png) | 按 **⇧⌘V** 搜索历史记录，悬停后按空格预览，支持置顶与图片文字识别。 |
| [键盘锁](docs/screenshots/console-keyboard-lock.png) | 清洁键盘时暂时屏蔽按键。点击底部浮条或按 **⌃⌥⌘U** 解锁。 |
| [空间清理与启动项](docs/screenshots/console-space-cleaner.png) | 按需扫描，逐项核对文件路径和处理方式。永久删除的文件无法从废纸篓恢复，移入废纸篓的文件仍占用空间。 |

## 权限和数据

- **定位服务**用于读取 Wi-Fi 名称和扫描附近网络。未授权时，部分网络信息不可见。
- **蓝牙**用于读取已配对设备的状态和电量、连接及断开设备。
- **辅助功能**用于滚轮翻转、键盘锁和自动粘贴。可按需授权。
- 系统采样、剪贴板历史和 OCR 在本机处理。剪贴板可能包含敏感内容，可调整保留时间或停用模块。
- 自动检查更新默认开启。距上次检查满 24 小时后，下次启动会向 GitHub 请求版本信息。可在「控制台 → 模块总览 → 软件更新」关闭。

## 从源码构建

使用包含 macOS 26 或更新 SDK 的 Command Line Tools，无需完整 Xcode 或第三方 Swift 包。首次安装工具链可执行 `xcode-select --install`。

```bash
git clone https://github.com/vvkis/YOMO.git
cd YOMO
./scripts/build-app.sh
open dist/YOMO.app
```

| 命令 | 用途 |
| --- | --- |
| `./scripts/test.sh` | 运行回归测试，包括设备状态、剪贴板、清理和浮窗切页。 |
| `./scripts/build-release.sh` | 在 `dist/` 生成双架构应用、DMG、源码 ZIP 和 SHA-256 校验文件。 |
| `./scripts/test.sh --release` | 构建发布包后运行，检查安装包校验和解包流程，不替换已安装的应用。 |

构建缓存放在仓库同级的 `tmp/` 目录。反馈问题时，请在 [Issues](https://github.com/vvkis/YOMO/issues) 附上 YOMO 版本、macOS 版本和复现步骤，截图请遮盖个人信息。
