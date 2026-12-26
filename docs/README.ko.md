<p align="center">
  <img src="../assets/icon.png" width="128" height="128" alt="QRDrop Logo" />
</p>

<h1 align="center">QRDrop</h1>

<p align="center">
  가벼운 macOS 메뉴 막대 LAN QR 코드 양방향 파일 전송 도구 · 클라우드 없음 · 외부 의존성 제로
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
  <a href="README.ja.md">日本語</a> ·
  <strong>한국어</strong> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

---

<p align="center">
  <img src="../assets/screenshots-overview-ko.png" width="760" alt="QRDrop 보내기 및 받기 모드 미리보기" />
</p>

## 소개

**QRDrop**은 Swift / SwiftUI로 제작된 네이티브 macOS 메뉴 막대 앱으로, **Mac ⇄ 스마트폰 간 LAN QR 코드 양방향 파일 전송**을 지원합니다. 파일이나 폴더를 끌어다 놓아 QR 코드로 다운로드하거나, **수신** 모드로 전환해 스마트폰의 사진·동영상·임의 파일을 Mac으로 직접 전송할 수 있으며 클라우드 서버를 전혀 거치지 않습니다.

## 주요 기능

- **외부 의존성 제로**: Apple 네이티브 `Network.framework` (`NWListener`), `CoreImage`, `AppKit`, `SwiftUI`만으로 제작. Universal(`arm64` + `x86_64`) DMG 크기 약 **1.4 MB**.
- **양방향 전송 (보내기 & 받기)**
  - **보내기 (Mac → 휴대폰)**: 단일 파일 `128 KB` 청크 스트리밍(HTTP `Range` `206 / 416 / HEAD`, RFC 5987 다국어 파일명) 및 폴더 이중 모드(개별 다운로드 / 임시 파일 없는 스트리밍 **ZIP Store**).
  - **받기 (휴대폰 → Mac)**: 모바일에서 여러 파일을 순차 큐로 업로드(실시간 진행률, 속도, 취소/재시도). Mac에서 `128 KB` 단위로 `.part` 임시 파일에 스트리밍 저장 후 덮어쓰기 없이 원자적으로 이름 변경(기본 저장 경로: `~/Downloads/QRDrop`, 클릭 시 Finder에서 위치 표시).
- **모바일 랜딩 페이지 최적화**: 외부 CDN 없는 반응형 HTML(라이트/다크 자동 전환) 및 WeChat(`MicroMessenger`) / Alipay(`AlipayClient`) 인앱 브라우저 안내 오버레이 지원.
- **네트워크 인터페이스 선택 및 절전 방지**: `getifaddrs`로 활성 IPv4 인터페이스 자동 탐색(`en0` > `en1` > 사설 대역), 실행 중 시스템 절전 방지 및 10분 유휴 자동 종료 옵션 제공.
- **보안**: 세션마다 8자리 랜덤 토큰(`/s/<token>/`) 발급, 경로 탐색 공격 및 외부 심볼릭 링크 차단(`403`), 단일 인스턴스 실행 보호.

## 설치 및 사용법

1. [Releases](https://github.com/johnadamzyw/qrdrop/releases)에서 최신 `QRDrop-1.0.4.dmg`를 다운로드합니다.
2. `.dmg`를 열고 **QRDrop.app**을 **Applications** 폴더로 드래그합니다.
3. 현재 릴리스는 로컬 ad-hoc 서명(Apple 공증 미적용) 상태이므로, 처음 실행 시 *"개발자를 확인할 수 없음"* 또는 *"손상됨"* 경고가 표시되면 터미널에서 한 번 실행하세요:
   ```bash
   xattr -dr com.apple.quarantine /Applications/QRDrop.app
   ```
   또는 **시스템 설정 → 개인정보 보호 및 보안**에서 **확인 없이 열기**를 클릭하세요.
4. 처음 공유/수신 시 macOS 로컬 네트워크 및 수신 연결 허용 팝업에서 **허용**을 클릭합니다.
5. 메뉴 막대의 QRDrop 아이콘을 클릭해 **보내기 / 받기** 모드를 선택하고 QR 코드를 스캔하세요.

## 소스에서 빌드 및 테스트

요구 사항: macOS 13.0+, Swift 5.9+

```bash
swift test
./scripts/build_app.sh
./scripts/build_dmg.sh
```

## 라이선스

[MIT License](../LICENSE)에 따라 배포됩니다. 상업적·비상업적 용도 모두 자유롭게 사용, 수정 및 배포할 수 있습니다.
