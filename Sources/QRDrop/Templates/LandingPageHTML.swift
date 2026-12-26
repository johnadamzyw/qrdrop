import Foundation

enum LandingPageHTML {
    static func render(item: SharedItem, token: String) -> String {
        switch item {
        case .file(_, let name, let size):
            return renderSingleFile(
                name: name,
                formattedSize: ByteCountFormatter.string(fromByteCount: size, countStyle: .file),
                downloadURL: "/s/\(token)/download",
                token: token
            )
        case .folder(_, let name, let files, let totalSize):
            return renderFolder(
                name: name,
                files: files,
                formattedTotalSize: ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file),
                token: token
            )
        }
    }

    static func escapeHTML(_ string: String) -> String {
        var result = ""
        result.reserveCapacity(string.count)
        for ch in string {
            switch ch {
            case "&": result.append("&amp;")
            case "<": result.append("&lt;")
            case ">": result.append("&gt;")
            case "\"": result.append("&quot;")
            case "'": result.append("&#39;")
            default: result.append(ch)
            }
        }
        return result
    }

    private static func renderSingleFile(
        name: String,
        formattedSize: String,
        downloadURL: String,
        token: String
    ) -> String {
        let escapedName = escapeHTML(name)
        let escapedURL = escapeHTML(downloadURL)

        let body = """
        <main class="card">
          <div class="badge">\(escapeHTML(L10n.text(.dlSingleBadge)))</div>
          <div class="icon-wrap" aria-hidden="true">
            <svg viewBox="0 0 24 24" width="38" height="38" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round">
              <path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/>
              <polyline points="14 2 14 8 20 8"/>
              <line x1="12" y1="18" x2="12" y2="12"/>
              <polyline points="9 15 12 18 15 15"/>
            </svg>
          </div>
          <h1 class="title">\(escapedName)</h1>
          <p class="meta">\(escapeHTML(L10n.format(.dlFileSizePrefix, formattedSize)))</p>
          <a class="btn-primary" href="\(escapedURL)" download>
            <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
              <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/>
              <polyline points="7 10 12 15 17 10"/>
              <line x1="12" y1="15" x2="12" y2="3"/>
            </svg>
            <span>\(escapeHTML(L10n.text(.dlSingleButton)))</span>
          </a>
          <p class="hint">\(escapeHTML(L10n.text(.dlSingleHint)))</p>
        </main>
        """
        return wrapDocument(title: escapedName, token: token, body: body)
    }

    private static func renderFolder(
        name: String,
        files: [SharedFileEntry],
        formattedTotalSize: String,
        token: String
    ) -> String {
        let escapedName = escapeHTML(name)
        let zipURL = escapeHTML("/s/\(token)/archive.zip")

        let fileRowsHTML: String
        if files.isEmpty {
            fileRowsHTML = """
            <div class="empty">\(escapeHTML(L10n.text(.dlFolderEmpty)))</div>
            """
        } else {
            fileRowsHTML = files.map { entry in
                let escapedPath = escapeHTML(entry.relativePath)
                let escapedSize = escapeHTML(entry.formattedSize)
                let href = escapeHTML("/s/\(token)/files/\(entry.encodedURLPath)")
                return """
                <a class="file-row" href="\(href)" download>
                  <div class="file-info">
                    <span class="file-name">\(escapedPath)</span>
                    <span class="file-size">\(escapedSize)</span>
                  </div>
                  <span class="file-action" aria-hidden="true">
                    <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
                      <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/>
                      <polyline points="7 10 12 15 17 10"/>
                      <line x1="12" y1="15" x2="12" y2="3"/>
                    </svg>
                  </span>
                </a>
                """
            }.joined(separator: "\n")
        }

        let body = """
        <main class="card card-folder">
          <div class="badge">\(escapeHTML(L10n.text(.dlFolderBadge)))</div>
          <div class="icon-wrap folder-icon" aria-hidden="true">
            <svg viewBox="0 0 24 24" width="38" height="38" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round">
              <path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/>
            </svg>
          </div>
          <h1 class="title">\(escapedName)</h1>
          <p class="meta">\(escapeHTML(L10n.format(.dlFolderMeta, files.count, formattedTotalSize)))</p>
          <a class="btn-primary" href="\(zipURL)" download>
            <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
              <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/>
              <polyline points="7 10 12 15 17 10"/>
              <line x1="12" y1="15" x2="12" y2="3"/>
            </svg>
            <span>\(escapeHTML(L10n.text(.dlFolderZipButton)))</span>
          </a>
          <section class="file-list-wrap" aria-label="files">
            <div class="list-header">\(escapeHTML(L10n.text(.dlFolderListHeader)))</div>
            <div class="file-list">
              \(fileRowsHTML)
            </div>
          </section>
          <p class="hint">\(escapeHTML(L10n.text(.dlFolderHint)))</p>
        </main>
        """
        return wrapDocument(title: escapedName, token: token, body: body)
    }

    private static func wrapDocument(title: String, token: String, body: String) -> String {
        let escapedToken = escapeHTML(token)
        return """
        <!DOCTYPE html>
        <html lang="\(L10n.current.htmlLang)">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
          <meta name="color-scheme" content="light dark">
          <title>\(title) - QRDrop</title>
          <style>
            :root {
              color-scheme: light dark;
              --bg: #f3f5f9;
              --card: #ffffff;
              --text: #111827;
              --muted: #6b7280;
              --accent: #007aff;
              --accent-pressed: #0062cc;
              --border: rgba(17, 24, 39, 0.09);
              --row-bg: #f9fafb;
              --row-hover: #eef2ff;
              --badge-bg: rgba(0, 122, 255, 0.1);
              --badge-text: #0062cc;
              --shadow: 0 16px 40px rgba(17, 24, 39, 0.08);
            }
            @media (prefers-color-scheme: dark) {
              :root {
                --bg: #0b0e14;
                --card: #161b26;
                --text: #f3f4f6;
                --muted: #9ca3af;
                --accent: #2f8cff;
                --accent-pressed: #1d75e8;
                --border: rgba(255, 255, 255, 0.1);
                --row-bg: #1e2534;
                --row-hover: #252e42;
                --badge-bg: rgba(47, 140, 255, 0.18);
                --badge-text: #7cc0ff;
                --shadow: 0 18px 46px rgba(0, 0, 0, 0.45);
              }
            }
            * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
            html, body {
              margin: 0;
              padding: 0;
              min-height: 100%;
              background: var(--bg);
              color: var(--text);
              font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", sans-serif;
            }
            body {
              display: flex;
              align-items: center;
              justify-content: center;
              padding: 20px 16px calc(24px + env(safe-area-inset-bottom));
            }
            .card {
              width: 100%;
              max-width: 440px;
              background: var(--card);
              border: 1px solid var(--border);
              border-radius: 22px;
              padding: 28px 22px 24px;
              box-shadow: var(--shadow);
              text-align: center;
            }
            .card-folder { max-width: 520px; }
            .badge {
              display: inline-block;
              padding: 5px 12px;
              border-radius: 999px;
              background: var(--badge-bg);
              color: var(--badge-text);
              font-size: 12px;
              font-weight: 600;
              letter-spacing: 0.2px;
              margin-bottom: 18px;
            }
            .icon-wrap {
              width: 72px;
              height: 72px;
              margin: 0 auto 14px;
              border-radius: 18px;
              display: flex;
              align-items: center;
              justify-content: center;
              background: var(--badge-bg);
              color: var(--accent);
            }
            .folder-icon { color: #3b82f6; }
            .title {
              margin: 0 0 8px;
              font-size: 20px;
              line-height: 1.35;
              font-weight: 700;
              word-break: break-word;
            }
            .meta {
              margin: 0 0 22px;
              font-size: 14px;
              color: var(--muted);
            }
            .btn-primary {
              display: flex;
              align-items: center;
              justify-content: center;
              gap: 8px;
              width: 100%;
              min-height: 52px;
              padding: 14px 18px;
              border-radius: 14px;
              background: var(--accent);
              color: #ffffff;
              text-decoration: none;
              font-size: 16px;
              font-weight: 600;
              transition: background-color 0.15s ease, transform 0.1s ease;
            }
            .btn-primary:active {
              background: var(--accent-pressed);
              transform: scale(0.985);
            }
            .file-list-wrap {
              margin-top: 22px;
              text-align: left;
            }
            .list-header {
              font-size: 13px;
              font-weight: 600;
              color: var(--muted);
              margin-bottom: 10px;
              padding-left: 4px;
            }
            .file-list {
              display: flex;
              flex-direction: column;
              gap: 8px;
              max-height: 52vh;
              overflow-y: auto;
              -webkit-overflow-scrolling: touch;
            }
            .file-row {
              display: flex;
              align-items: center;
              justify-content: space-between;
              gap: 12px;
              padding: 13px 14px;
              border-radius: 12px;
              background: var(--row-bg);
              border: 1px solid var(--border);
              text-decoration: none;
              color: var(--text);
              min-height: 54px;
            }
            .file-row:active { background: var(--row-hover); }
            .file-info {
              min-width: 0;
              display: flex;
              flex-direction: column;
              gap: 3px;
            }
            .file-name {
              font-size: 14px;
              font-weight: 500;
              word-break: break-all;
            }
            .file-size {
              font-size: 12px;
              color: var(--muted);
            }
            .file-action {
              flex-shrink: 0;
              width: 34px;
              height: 34px;
              border-radius: 10px;
              background: var(--badge-bg);
              color: var(--accent);
              display: flex;
              align-items: center;
              justify-content: center;
            }
            .empty {
              padding: 20px;
              text-align: center;
              color: var(--muted);
              font-size: 14px;
              background: var(--row-bg);
              border-radius: 12px;
            }
            .hint {
              margin: 18px 0 0;
              font-size: 12px;
              line-height: 1.5;
              color: var(--muted);
            }
            .ua-overlay {
              position: fixed;
              inset: 0;
              z-index: 9999;
              background: rgba(0, 0, 0, 0.72);
              backdrop-filter: blur(4px);
              display: none;
              padding: 16px;
            }
            .ua-overlay.visible { display: block; }
            .ua-banner {
              position: relative;
              max-width: 420px;
              margin: 8px auto 0;
              background: #ffffff;
              color: #111827;
              border-radius: 16px;
              padding: 18px 20px;
              box-shadow: 0 12px 32px rgba(0, 0, 0, 0.28);
              text-align: left;
            }
            .ua-arrow {
              position: fixed;
              top: 10px;
              right: 20px;
              color: #ffffff;
              font-size: 28px;
              font-weight: 700;
              line-height: 1;
            }
            .ua-title {
              font-size: 16px;
              font-weight: 700;
              margin: 0 0 6px;
            }
            .ua-desc {
              font-size: 14px;
              color: #374151;
              margin: 0 0 14px;
              line-height: 1.5;
            }
            .ua-close {
              appearance: none;
              border: none;
              background: #f3f4f6;
              color: #111827;
              font-size: 13px;
              font-weight: 600;
              padding: 8px 14px;
              border-radius: 10px;
              cursor: pointer;
            }
          </style>
        </head>
        <body>
          <div id="ua-overlay" class="ua-overlay" role="dialog" aria-modal="true" aria-labelledby="ua-title">
            <div class="ua-arrow" aria-hidden="true">↗</div>
            <div class="ua-banner">
              <p id="ua-title" class="ua-title">\(escapeHTML(L10n.text(.uaTitle)))</p>
              <p class="ua-desc">\(L10n.text(.uaDescDownload))</p>
              <button type="button" class="ua-close" id="ua-dismiss">\(escapeHTML(L10n.text(.uaDismiss)))</button>
            </div>
          </div>
          \(body)
          <script>
            (function () {
              var ua = navigator.userAgent || "";
              if (/MicroMessenger|AlipayClient/i.test(ua)) {
                var overlay = document.getElementById("ua-overlay");
                var dismiss = document.getElementById("ua-dismiss");
                if (overlay) overlay.classList.add("visible");
                if (dismiss) {
                  dismiss.addEventListener("click", function () {
                    overlay.classList.remove("visible");
                  });
                }
              }
              var statusURL = "/s/\(escapedToken)/status";
              setInterval(function () {
                if (document.hidden) return;
                fetch(statusURL, { cache: "no-store" })
                  .then(function (r) { return r.ok ? r.json() : null; })
                  .then(function (data) {
                    if (data && data.mode && data.mode !== "send") {
                      location.reload();
                    }
                  })
                  .catch(function () {});
              }, 2000);
            })();
          </script>
        </body>
        </html>
        """
    }
}
