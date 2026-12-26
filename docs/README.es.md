<p align="center">
  <img src="../assets/icon.png" width="128" height="128" alt="QRDrop Logo" />
</p>

<h1 align="center">QRDrop</h1>

<p align="center">
  Ligera utilidad de barra de menús en macOS para transferir archivos en LAN mediante código QR · Sin nube · Sin dependencias externas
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
  <a href="README.ko.md">한국어</a> ·
  <strong>Español</strong> ·
  <a href="README.fr.md">Français</a>
</p>

---

<p align="center">
  <img src="../assets/screenshots-overview-es.png" width="760" alt="Vista previa de QRDrop en modos Enviar y Recibir" />
</p>

## Descripción

**QRDrop** es una aplicación nativa de Swift / SwiftUI para la barra de menús de macOS que permite **transferencias bidireccionales de archivos por LAN mediante código QR entre Mac y móviles**. Arrastra cualquier archivo o carpeta para generar un QR de descarga o cambia al modo **Recibir** para subir fotos, vídeos y archivos desde tu teléfono directamente al Mac, sin servidores en la nube.

## Características principales

- **Sin dependencias externas**: Construida exclusivamente con `Network.framework` (`NWListener`), `CoreImage`, `AppKit` y `SwiftUI`. El DMG Universal (`arm64` + `x86_64`) pesa unos **1.4 MB**.
- **Transferencia bidireccional (Enviar y Recibir)**
  - **Enviar (Mac → Móvil)**: Descarga en streaming por bloques de `128 KB` (soporte completo de HTTP `Range` `206 / 416 / HEAD` y nombres UTF-8 RFC 5987) y modo carpeta dual (archivos individuales o **ZIP Store** en streaming sin archivos temporales en disco).
  - **Recibir (Móvil → Mac)**: Cola secuencial de subida múltiple (`XMLHttpRequest` con barra de progreso, velocidad, cancelar/reintentar). Escritura en streaming a `.part` con promoción atómica sin sobrescribir archivos existentes (ruta por defecto: `~/Downloads/QRDrop`; haz clic para mostrar en Finder).
- **Páginas móviles responsivas**: HTML autónomo (modo claro/oscuro automático, sin CDN externos) con aviso automático en navegadores integrados de WeChat (`MicroMessenger`) y Alipay (`AlipayClient`).
- **Detección de red y prevención de reposo**: Enumera interfaces IPv4 activas con `getifaddrs` (`en0` > `en1` > rangos privados), evita el reposo del sistema durante la transferencia e incluye cierre automático tras 10 minutos de inactividad.
- **Seguridad**: Token aleatorio de 8 caracteres por sesión (`/s/<token>/`), validación estricta de rutas y enlaces simbólicos (bloqueando escapes con `403`) y protección de instancia única.

## Instalación y uso

1. Descarga `QRDrop-1.0.4.dmg` desde [Releases](https://github.com/johnadamzyw/qrdrop/releases).
2. Abre el `.dmg` y arrastra **QRDrop.app** a **Aplicaciones**.
3. Como la compilación actual usa firma ad-hoc local (sin notarización de Apple), si macOS muestra *"no se puede verificar"* o *"está dañado"*, ejecuta una vez:
   ```bash
   xattr -dr com.apple.quarantine /Applications/QRDrop.app
   ```
   O ve a **Ajustes del Sistema → Privacidad y seguridad** y pulsa **Abrir de todos modos**.
4. Permite el acceso a la red local / conexiones entrantes cuando macOS lo solicite.
5. Haz clic en el icono de QRDrop en la barra de menús, elige **Enviar** o **Recibir** y escanea el código QR.

## Compilar y probar desde el código fuente

Requisitos: macOS 13.0+, Swift 5.9+

```bash
swift test
./scripts/build_app.sh
./scripts/build_dmg.sh
```

## Licencia

Distribuido bajo la [MIT License](../LICENSE). Libre para uso personal, comercial, modificación y redistribución.
