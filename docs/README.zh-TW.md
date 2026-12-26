<p align="center">
  <img src="../assets/icon.png" width="128" height="128" alt="QRDrop Logo" />
</p>

<h1 align="center">QRDrop</h1>

<p align="center">
  輕量級 macOS 選單列區域網路掃碼雙向傳檔工具 · 零雲端 · 零第三方相依
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-blue?style=flat-square" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/swift-5.9%2B-orange?style=flat-square" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License" />
</p>

<p align="center">
  <a href="../README.md">简体中文</a> ·
  <a href="README.en.md">English</a> ·
  <strong>繁體中文</strong> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

---

<p align="center">
  <img src="../assets/screenshots-overview-zh-TW.png" width="760" alt="QRDrop 發送模式與接收模式介面預覽" />
</p>

## 簡介

**QRDrop** 是一款原生 Swift / SwiftUI 開發的 macOS 頂部選單列工具，支援 **Mac ⇄ 手機區域網路掃碼雙向傳輸**：拖入任意檔案或資料夾即可產生 QR Code 供手機下載，切換至「接收檔案」模式即可讓手機掃碼將相片、影片與任意檔案直接傳回 Mac，全程不經過任何雲端伺服器。

## 核心特色

- **零外部相依**：採用 Apple 原生 `Network.framework` (`NWListener`)、`CoreImage`、`AppKit` 與 `SwiftUI` 建構，Universal（`arm64` + `x86_64`）DMG 僅約 **1.4 MB**。
- **雙向傳輸（發送 & 接收）**
  - **發送檔案（Mac → 手機）**：支援單檔 `128 KB` 分塊串流下載（完整 HTTP `Range` `206 / 416 / HEAD` + RFC 5987 中文檔名）與資料夾雙模式（逐檔下載或串流 **ZIP Store** 封裝，不在磁碟產生暫存 `.zip`）。
  - **接收檔案（手機 → Mac）**：手機掃碼多選相片 / 任意檔案依序佇列上傳（即時進度條、速度、取消/重試），Mac 端以 `128 KB` 串流寫入 `.part` 暫存檔並原子重新命名防覆寫，預設儲存於 `~/Downloads/QRDrop`，點擊項目即可在 Finder 中顯示位置。
- **行動端頁面最佳化**：內嵌響應式 HTML（深淺色自動切換，無外部 CDN），自動偵測微信（`MicroMessenger`）與支付寶（`AlipayClient`）內建瀏覽器並提示改用預設瀏覽器開啟。
- **網卡偵測與防休眠**：透過 `getifaddrs` 自動列舉作用中 IPv4 網卡（優先順序 `en0` > `en1` > 私有網段），支援下拉切換並即時更新 QR Code；運作期間防止系統休眠，並支援「閒置 10 分鐘自動關閉服務」。
- **安全性與生命週期**：每次會話產生隨機 8 碼 Token（`/s/<token>/`），嚴格驗證路徑正規化與符號連結邊界（含懸空符號連結），阻擋路徑遍歷與越權存取（回傳 `403`）；內建單一執行個體保護。

## 安裝與使用

1. 前往 [Releases](https://github.com/johnadamzyw/qrdrop/releases) 下載最新的 `QRDrop-1.0.4.dmg`。
2. 開啟 `.dmg`，將 **QRDrop.app** 拖入 **Applications** 資料夾。
3. 由於目前 Release 採用本機 ad-hoc 簽章（尚未經過 Apple 公證），首次開啟若提示「無法驗證開發者」或「已損壞」，請在終端機執行一次：
   ```bash
   xattr -dr com.apple.quarantine /Applications/QRDrop.app
   ```
   或於 **系統設定 → 隱私權與安全性** 點選「仍要打開」。
4. 首次開始分享或接收時，若 macOS 詢問是否允許區域網路 / 連入網路連線，請點選「允許」。
5. 點擊頂部選單列 QRDrop 圖示：
   - **發送檔案**：拖入或選擇檔案 / 資料夾，手機掃碼即可下載。
   - **接收檔案**：切換到「接收檔案」分頁，手機掃碼即可多選上傳至 `~/Downloads/QRDrop`（可隨時變更目錄）。

## 本機建置與測試

環境需求：macOS 13.0+，Swift 5.9+（Xcode 或 Command Line Tools）。

```bash
# 執行單元與迴圈整合測試
swift test

# 編譯並組裝 dist/QRDrop.app
./scripts/build_app.sh

# 打包發佈用 dist/QRDrop-<version>.dmg
./scripts/build_dmg.sh
```

## 授權條款

本專案採用 [MIT License](../LICENSE) 授權，允許任何形式的免費使用、修改、散佈與商業用途。
