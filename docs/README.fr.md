<p align="center">
  <img src="../assets/icon.png" width="128" height="128" alt="QRDrop Logo" />
</p>

<h1 align="center">QRDrop</h1>

<p align="center">
  Utilitaire léger de barre de menus macOS pour transférer des fichiers en LAN par QR code · Sans cloud · Zéro dépendance externe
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
  <a href="README.es.md">Español</a> ·
  <strong>Français</strong>
</p>

---

<p align="center">
  <img src="../assets/screenshots-overview-fr.png" width="760" alt="Aperçu de QRDrop en modes Envoyer et Recevoir" />
</p>

## Présentation

**QRDrop** est une application macOS native (Swift / SwiftUI) résidant dans la barre de menus pour des **transferts bidirectionnels en réseau local par QR code entre Mac et mobile**. Glissez-déposez un fichier ou un dossier pour générer un QR code de téléchargement, ou passez en mode **Recevoir** pour envoyer photos, vidéos et fichiers depuis votre téléphone directement vers votre Mac—sans aucun serveur cloud.

## Fonctionnalités principales

- **Zéro dépendance externe** : Développée uniquement avec `Network.framework` (`NWListener`), `CoreImage`, `AppKit` et `SwiftUI`. Le DMG Universel (`arm64` + `x86_64`) pèse environ **1,4 Mo**.
- **Transfert bidirectionnel (Envoyer & Recevoir)**
  - **Envoyer (Mac → Mobile)** : Streaming par blocs de `128 Ko` (support complet HTTP `Range` `206 / 416 / HEAD`, noms UTF-8 RFC 5987) et mode dossier double (téléchargement individuel ou archive **ZIP Store** en streaming sans fichier temporaire).
  - **Recevoir (Mobile → Mac)** : File d’envoi séquentielle multi-fichiers (`XMLHttpRequest` avec barre de progression, vitesse, annulation/reprise). Écriture en streaming vers `.part` puis renommage atomique sans écrasement (dossier par défaut : `~/Downloads/QRDrop`, clic pour afficher dans le Finder).
- **Pages mobiles responsives** : HTML autonome (mode clair/sombre automatique, sans CDN externe) avec détection des navigateurs intégrés WeChat (`MicroMessenger`) et Alipay (`AlipayClient`).
- **Détection réseau & anti-veille** : Énumère les interfaces IPv4 actives via `getifaddrs` (`en0` > `en1` > réseaux privés), empêche la mise en veille pendant le transfert et propose l’arrêt automatique après 10 minutes d’inactivité.
- **Sécurité** : Jeton aléatoire de 8 caractères par session (`/s/<token>/`), validation stricte des chemins et liens symboliques (blocage des évasions en `403`) et protection contre les instances multiples.

## Installation et utilisation

1. Téléchargez `QRDrop-1.0.4.dmg` depuis [Releases](https://github.com/johnadamzyw/qrdrop/releases).
2. Ouvrez le `.dmg` et glissez **QRDrop.app** dans **Applications**.
3. L’application utilisant une signature ad-hoc locale (non notariée par Apple), si macOS affiche *« impossible de vérifier »* ou *« est endommagé »*, exécutez une fois :
   ```bash
   xattr -dr com.apple.quarantine /Applications/QRDrop.app
   ```
   Ou allez dans **Réglages Système → Confidentialité et sécurité** et cliquez sur **Ouvrir quand même**.
4. Autorisez l’accès au réseau local et aux connexions entrantes lorsque macOS le demande.
5. Cliquez sur l’icône QRDrop dans la barre de menus, choisissez **Envoyer** ou **Recevoir** et scannez le QR code.

## Compiler et tester depuis les sources

Prérequis : macOS 13.0+, Swift 5.9+

```bash
swift test
./scripts/build_app.sh
./scripts/build_dmg.sh
```

## Licence

Distribué sous licence [MIT](../LICENSE). Libre pour tout usage personnel, commercial, modification et redistribution.
