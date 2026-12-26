<p align="center">
  <img src="../assets/icon.png" width="128" height="128" alt="QRDrop Logo" />
</p>

<h1 align="center">QRDrop</h1>

<p align="center">
  軽量な macOS メニューバー用 LAN QRコード双方向ファイル転送ツール · クラウド不要 · 外部依存ゼロ
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-blue?style=flat-square" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/swift-5.9%2B-orange?style=flat-square" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License" />
</p>

<p align="center">
  <a href="../README.md">简体中文</a> ·
  <a href="README.en.md">English</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <strong>日本語</strong> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

---

<p align="center">
  <img src="../assets/screenshots-overview-ja.png" width="760" alt="QRDrop 送信・受信モード プレビュー" />
</p>

## 概要

**QRDrop** は Swift / SwiftUI で開発されたネイティブ macOS メニューバーアプリです。**Mac ⇄ スマートフォン間の LAN QRコード双方向ファイル転送**に対応しており、ファイルやフォルダをドロップして QRコードで配信したり、「受信」モードに切り替えてスマホから写真・動画・各種ファイルを Mac へ直接アップロードしたりできます。クラウドサーバーは一切使用しません。

## 主な特徴

- **外部依存ゼロ**：Apple 純正の `Network.framework` (`NWListener`)、`CoreImage`、`AppKit`、`SwiftUI` のみで構築。Universal（`arm64` + `x86_64`）DMG はわずか約 **1.4 MB**。
- **双方向転送（送信 & 受信）**
  - **送信（Mac → スマホ）**：単一ファイルの `128 KB` チャンクストリーミング配信（HTTP `Range` `206 / 416 / HEAD`・RFC 5987 日本語/中国語ファイル名対応）およびフォルダ共有（個別ダウンロード / 一時ファイルを作らないストリーミング **ZIP Store**）。
  - **受信（スマホ → Mac）**：スマホから複数ファイルを順番にキューアップロード（進捗バー・速度表示・キャンセル/再試行）。Mac 側では `128 KB` ずつ `.part` 一時ファイルへ書き込み、上書き防止付きでアトミックに保存（デフォルト：`~/Downloads/QRDrop`、クリックで Finder 表示）。
- **モバイル向けランディングページ**：外部 CDN 不要のレスポンシブ HTML（ライト/ダーク自動対応）。WeChat（`MicroMessenger`）・Alipay（`AlipayClient`）アプリ内ブラウザを検出し、標準ブラウザでの閲覧を案内します。
- **ネットワークインターフェース選択 & スリープ防止**：`getifaddrs` で有効な IPv4 を自動列挙（`en0` > `en1` > プライベートIP）。稼働中はスリープを抑止し、10分間のアイドル自動終了にも対応。
- **セキュリティ**：セッションごとにランダムな 8 文字トークン（`/s/<token>/`）を発行。パストラバーサルやルート外へのシンボリックリンク（壊れたリンク含む）を `403` で拒否し、シングルインスタンス保護も備えています。

## インストールと使い方

1. [Releases](https://github.com/johnadamzyw/qrdrop/releases) から最新の `QRDrop-1.0.4.dmg` をダウンロードします。
2. `.dmg` を開き、**QRDrop.app** を **Applications** フォルダにドラッグします。
3. 現在はローカル ad-hoc 署名（Apple 公証未取得）のため、初回起動時に「開発元を検証できません」または「壊れている」と表示される場合は以下を実行してください：
   ```bash
   xattr -dr com.apple.quarantine /Applications/QRDrop.app
   ```
   または **システム設定 → プライバシーとセキュリティ** から「このまま開く」を選択してください。
4. 初回の共有/受信時にローカルネットワークや着信接続の許可を求められたら「許可」をクリックします。
5. メニューバーの QRDrop アイコンから「送信」または「受信」タブを選択して QRコードをスキャンします。

## ソースからのビルドとテスト

必要環境：macOS 13.0+、Swift 5.9+

```bash
swift test
./scripts/build_app.sh
./scripts/build_dmg.sh
```

## ライセンス

[MIT License](../LICENSE) のもとで公開されています。商用・非商用を問わず自由に利用・改変・配布できます。
