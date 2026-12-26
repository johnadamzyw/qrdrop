<p align="center">
  <img src="assets/icon.png" width="128" height="128" alt="QRDrop Logo" />
</p>

<h1 align="center">QRDrop</h1>

<p align="center">
  轻量级 macOS 菜单栏局域网扫码双向传文件工具 · 零云端 · 零第三方依赖
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-blue?style=flat-square" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/swift-5.9%2B-orange?style=flat-square" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License" />
</p>

<p align="center">
  <strong>简体中文</strong> ·
  <a href="docs/README.en.md">English</a> ·
  <a href="docs/README.zh-TW.md">繁體中文</a> ·
  <a href="docs/README.ja.md">日本語</a> ·
  <a href="docs/README.ko.md">한국어</a> ·
  <a href="docs/README.es.md">Español</a> ·
  <a href="docs/README.fr.md">Français</a>
</p>

---

<p align="center">
  <img src="assets/screenshots-overview.png" width="760" alt="QRDrop 发送模式与接收模式界面预览" />
</p>

## 简介

**QRDrop** 是一款原生 Swift / SwiftUI 开发的 macOS 顶部菜单栏工具，支持 **Mac ⇄ 手机局域网扫码双向传输**：拖入文件或文件夹即可生成二维码供手机下载，切换「接收文件」模式即可让手机扫码把照片、视频和任意文件直接传回 Mac，全程不经任何云端服务器。

## 核心特性

- **零外部依赖**：基于 Apple 原生 `Network.framework` (`NWListener`)、`CoreImage`、`AppKit` 与 `SwiftUI` 构建，Universal（`arm64` + `x86_64`）DMG 约 **1.4 MB**。
- **双向传输（发送 & 接收）**
  - **发送文件（Mac → 手机）**：支持单文件 `128 KB` 分块流式下载（完整 HTTP `Range` `206 / 416 / HEAD` + RFC 5987 中文文件名）及文件夹双模式（逐个下载或纯流式 **ZIP Store** 打包，零临时磁盘文件）。
  - **接收文件（手机 → Mac）**：手机扫码多选照片 / 任意文件按顺序队列上传（实时进度条、速度、取消/重试），Mac 端 `128 KB` 流式写入 `.part` 临时文件并原子重命名防覆盖，默认保存至 `~/Downloads/QRDrop`，点击记录可在 Finder 中高亮定位。
- **移动端落地页优化**：内嵌响应式 HTML（暗色/亮色自适应，无外部 CDN），自动检测微信（`MicroMessenger`）与支付宝（`AlipayClient`）内置浏览器并提示在默认浏览器中打开。
- **网卡探测与防休眠**：自动通过 `getifaddrs` 枚举活跃 IPv4 网卡（优先级 `en0` > `en1` > 私有网段），支持下拉切换并实时刷新二维码；运行期间自动防止系统休眠，支持「空闲 10 分钟自动关闭服务」。
- **安全与生命周期**：每次会话随机生成 8 位 Token（`/s/<token>/`），严格校验路径标准化与软链接边界（含悬空软链接），阻止路径穿越与越权访问（返回 `403`）；内置单实例保护，重复打开自动唤起已有窗口。

## 安装与使用

1. 前往 [Releases](https://github.com/johnadamzyw/qrdrop/releases) 下载最新的 `QRDrop-1.0.3.dmg`。
2. 打开 `.dmg`，将 **QRDrop.app** 拖入 **Applications** 文件夹。
3. 由于当前 Release 使用本地 ad-hoc 签名（暂未经过 Apple 公证），首次打开若提示「无法验证开发者」或「已损坏」，请在终端执行一次：
   ```bash
   xattr -dr com.apple.quarantine /Applications/QRDrop.app
   ```
   或在 **系统设置 → 隐私与安全性** 中点击「仍要打开」。
4. 首次开始分享或接收时，如 macOS 询问是否允许本地网络 / 传入网络连接，点击「允许」。
5. 点击顶部菜单栏 QRDrop 图标：
   - **发送文件**：拖入或选择文件 / 文件夹，手机扫码即可下载。
   - **接收文件**：切换至「接收文件」标签，手机扫码即可选择多文件上传至 `~/Downloads/QRDrop`（可随时更改目录）。

## 本地构建与测试

环境要求：macOS 13.0+，Swift 5.9+（Xcode 或 Command Line Tools）。

```bash
# 运行单元与回环集成测试
swift test

# 编译并组装 dist/QRDrop.app
./scripts/build_app.sh

# 打包发布用 dist/QRDrop-<version>.dmg
./scripts/build_dmg.sh
```

重新生成应用图标（如需修改图标设计）：

```bash
swift scripts/generate_icon.swift /tmp/AppIcon-1024.png
```

## 项目结构

```text
qrdrop/
├── Package.swift
├── LICENSE
├── README.md
├── docs/
│   ├── README.en.md
│   ├── README.zh-TW.md
│   ├── README.ja.md
│   ├── README.ko.md
│   ├── README.es.md
│   └── README.fr.md
├── assets/
│   ├── AppIcon.icns
│   └── icon.png
├── scripts/
│   ├── build_app.sh              # 构建并打包 dist/QRDrop.app
│   ├── build_dmg.sh              # 构建并打包发布用 .dmg
│   └── generate_icon.swift       # 生成 C2 矢量应用图标
├── Sources/QRDrop/
│   ├── QRDropApp.swift           # NSStatusItem + NSPopover 入口与菜单栏矢量图标
│   ├── Models/ShareState.swift   # 状态机、防休眠、空闲超时、文件枚举
│   ├── Services/
│   │   ├── NetworkInterfaceService.swift
│   │   ├── QRCodeGenerator.swift
│   │   ├── PathSecurity.swift
│   │   ├── ZipStreamProvider.swift
│   │   ├── UploadFileWriter.swift
│   │   └── FileShareServer.swift
│   ├── Templates/
│   │   ├── LandingPageHTML.swift
│   │   └── UploadPageHTML.swift
│   └── Views/PopoverContentView.swift
└── Tests/QRDropTests/
    ├── PathSecurityTests.swift
    ├── ContentDispositionTests.swift
    ├── FileShareServerTests.swift
    └── UploadFlowTests.swift
```

## 开源协议

本项目基于 [MIT License](LICENSE) 开源，允许任何形式的免费使用、修改、分发与商用。
