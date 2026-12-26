<p align="center">
  <img src="../assets/icon.png" width="128" height="128" alt="QRDrop Logo" />
</p>

<h1 align="center">QRDrop</h1>

<p align="center">
  Lightweight macOS menu bar LAN QR code file transfer tool · Zero cloud · Zero external dependencies
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-blue?style=flat-square" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/swift-5.9%2B-orange?style=flat-square" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License" />
</p>

<p align="center">
  <a href="../README.md">简体中文</a> ·
  <strong>English</strong> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

---

<p align="center">
  <img src="../assets/screenshots-overview.png" width="760" alt="QRDrop Send and Receive Mode Preview" />
</p>

## Overview

**QRDrop** is a native Swift / SwiftUI macOS menu bar app for **bidirectional LAN file transfers between Mac and mobile devices via QR code**. Drop any file or folder to generate a scannable download QR code, or switch to **Receive** mode so phones can upload photos, videos, and arbitrary files directly to your Mac—with no cloud servers involved.

## Features

- **Zero external dependencies**: Built solely with Apple native `Network.framework` (`NWListener`), `CoreImage`, `AppKit`, and `SwiftUI`. The Universal (`arm64` + `x86_64`) DMG is only **~1.4 MB**.
- **Bidirectional transfer (Send & Receive)**
  - **Send (Mac → Phone)**: Single-file streaming in `128 KB` chunks (full HTTP `Range` `206 / 416 / HEAD` + RFC 5987 UTF-8 filenames) and dual-mode folder sharing (individual file downloads or streaming **ZIP Store** archives with zero temp `.zip` files on disk).
  - **Receive (Phone → Mac)**: Sequential multi-file upload queue from mobile (`XMLHttpRequest` with live progress bar, speed, cancel/retry). Streams `128 KB` chunks straight into hidden `.part` temp files and atomically promotes them without overwriting existing files. Defaults to `~/Downloads/QRDrop`; click any entry to reveal it in Finder.
- **Mobile-friendly landing pages**: Self-contained responsive HTML (light/dark adaptive, no external CDNs) with automatic WeChat (`MicroMessenger`) and Alipay (`AlipayClient`) in-app browser overlay prompts.
- **Interface detection & sleep prevention**: Enumerates active IPv4 interfaces via `getifaddrs` (`en0` > `en1` > private ranges) with live switcher dropdown; prevents idle system sleep while active and supports optional 10-minute idle auto-stop.
- **Security & lifecycle**: Generates an 8-character random token per session (`/s/<token>/`), enforces strict path canonicalization and symlink boundary checks (blocking dangling symlink escapes with `403`), and includes single-instance protection.

## Installation & Usage

1. Download the latest `QRDrop-1.0.3.dmg` from [Releases](https://github.com/johnadamzyw/qrdrop/releases).
2. Open the `.dmg` and drag **QRDrop.app** into **Applications**.
3. Because current releases are ad-hoc signed (not yet Apple notarized), if macOS shows *"cannot be verified"* or *"is damaged"* on first launch, run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/QRDrop.app
   ```
   Or go to **System Settings → Privacy & Security** and click **Open Anyway**.
4. Allow local network / incoming connections when macOS prompts on first share or receive.
5. Click the QRDrop icon in the menu bar:
   - **Send**: Drop or pick a file/folder and scan with your phone to download.
   - **Receive**: Switch to the **Receive** tab, scan with your phone, and upload multiple files straight into `~/Downloads/QRDrop` (changeable anytime).

## Build & Test from Source

Requirements: macOS 13.0+, Swift 5.9+ (Xcode or Command Line Tools).

```bash
# Run unit and loopback integration tests
swift test

# Build and assemble dist/QRDrop.app
./scripts/build_app.sh

# Package dist/QRDrop-<version>.dmg
./scripts/build_dmg.sh
```

Regenerate the app icon:

```bash
swift scripts/generate_icon.swift /tmp/AppIcon-1024.png
```

## Project Structure

```text
qrdrop/
├── Package.swift
├── LICENSE
├── README.md
├── docs/                         # Localized README files
├── assets/
│   ├── AppIcon.icns
│   └── icon.png
├── scripts/
│   ├── build_app.sh              # Build and assemble dist/QRDrop.app
│   ├── build_dmg.sh              # Package release .dmg
│   └── generate_icon.swift       # Generate C2 vector app icon
├── Sources/QRDrop/
│   ├── QRDropApp.swift           # NSStatusItem + NSPopover entry & menu bar icon
│   ├── Models/ShareState.swift   # State machine, sleep prevention, idle timer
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

## License

Released under the [MIT License](../LICENSE). Free for personal, commercial, and any other use.
