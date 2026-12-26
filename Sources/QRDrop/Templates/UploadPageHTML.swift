import Foundation

enum UploadPageHTML {
    private static func jsString(_ value: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: [value], options: []),
           let arr = String(data: data, encoding: .utf8),
           arr.count >= 2 {
            return String(arr.dropFirst().dropLast())
        }
        return "\"\""
    }

    static func render(token: String) -> String {
        let escapedToken = LandingPageHTML.escapeHTML(token)
        let e = LandingPageHTML.escapeHTML
        return """
        <!DOCTYPE html>
        <html lang="\(L10n.current.htmlLang)">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
          <meta name="color-scheme" content="light dark">
          <title>\(e(L10n.text(.ulPageTitle)))</title>
          <style>
            :root {
              color-scheme: light dark;
              --bg: #f3f5f9;
              --card: #ffffff;
              --text: #111827;
              --muted: #6b7280;
              --accent: #007aff;
              --accent-pressed: #0062cc;
              --success: #16a34a;
              --danger: #dc2626;
              --border: rgba(17, 24, 39, 0.09);
              --row-bg: #f9fafb;
              --track: rgba(17, 24, 39, 0.1);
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
                --success: #22c55e;
                --danger: #f87171;
                --border: rgba(255, 255, 255, 0.1);
                --row-bg: #1e2534;
                --track: rgba(255, 255, 255, 0.14);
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
              max-width: 500px;
              background: var(--card);
              border: 1px solid var(--border);
              border-radius: 22px;
              padding: 26px 20px 22px;
              box-shadow: var(--shadow);
              text-align: center;
            }
            .badge {
              display: inline-block;
              padding: 5px 12px;
              border-radius: 999px;
              background: var(--badge-bg);
              color: var(--badge-text);
              font-size: 12px;
              font-weight: 600;
              margin-bottom: 16px;
            }
            .icon-wrap {
              width: 68px;
              height: 68px;
              margin: 0 auto 12px;
              border-radius: 18px;
              display: flex;
              align-items: center;
              justify-content: center;
              background: var(--badge-bg);
              color: var(--accent);
            }
            .title {
              margin: 0 0 6px;
              font-size: 20px;
              font-weight: 700;
            }
            .meta {
              margin: 0 0 20px;
              font-size: 13px;
              color: var(--muted);
            }
            .file-input {
              position: absolute;
              width: 1px;
              height: 1px;
              opacity: 0;
              pointer-events: none;
            }
            .btn-primary {
              display: flex;
              align-items: center;
              justify-content: center;
              gap: 8px;
              width: 100%;
              min-height: 54px;
              padding: 14px 18px;
              border: none;
              border-radius: 14px;
              background: var(--accent);
              color: #ffffff;
              font-size: 16px;
              font-weight: 600;
              cursor: pointer;
              transition: background-color 0.15s ease, transform 0.1s ease;
            }
            .btn-primary:active {
              background: var(--accent-pressed);
              transform: scale(0.985);
            }
            .queue-wrap {
              margin-top: 20px;
              text-align: left;
            }
            .queue-wrap.hidden { display: none; }
            .queue-header {
              font-size: 12px;
              font-weight: 600;
              color: var(--muted);
              margin-bottom: 10px;
              padding: 0 2px;
            }
            .queue-list {
              display: flex;
              flex-direction: column;
              gap: 10px;
              max-height: 46vh;
              overflow-y: auto;
              -webkit-overflow-scrolling: touch;
            }
            .item-card {
              background: var(--row-bg);
              border: 1px solid var(--border);
              border-radius: 13px;
              padding: 12px;
            }
            .item-top {
              display: flex;
              align-items: flex-start;
              justify-content: space-between;
              gap: 10px;
            }
            .item-info { min-width: 0; flex: 1; }
            .item-name {
              font-size: 14px;
              font-weight: 600;
              word-break: break-all;
              line-height: 1.35;
            }
            .item-sub {
              margin-top: 3px;
              font-size: 12px;
              color: var(--muted);
              line-height: 1.35;
            }
            .item-sub.ok { color: var(--success); }
            .item-sub.err { color: var(--danger); }
            .item-btn {
              flex-shrink: 0;
              appearance: none;
              border: 1px solid var(--border);
              background: var(--card);
              color: var(--text);
              font-size: 12px;
              font-weight: 600;
              padding: 6px 10px;
              border-radius: 9px;
              cursor: pointer;
            }
            .item-btn.danger { color: var(--danger); }
            .progress-track {
              margin-top: 9px;
              height: 6px;
              width: 100%;
              border-radius: 999px;
              background: var(--track);
              overflow: hidden;
            }
            .progress-fill {
              height: 100%;
              width: 0%;
              border-radius: 999px;
              background: var(--accent);
              transition: width 0.12s linear;
            }
            .progress-fill.done { background: var(--success); }
            .progress-fill.error { background: var(--danger); }
            .summary {
              margin-top: 16px;
              padding: 10px 12px;
              border-radius: 12px;
              background: var(--row-bg);
              border: 1px solid var(--border);
              font-size: 13px;
              font-weight: 600;
              color: var(--text);
            }
            .summary.hidden { display: none; }
            .hint {
              margin: 16px 0 0;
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
              <p id="ua-title" class="ua-title">\(e(L10n.text(.uaTitle)))</p>
              <p class="ua-desc">\(L10n.text(.uaDescUpload))</p>
              <button type="button" class="ua-close" id="ua-dismiss">\(e(L10n.text(.uaDismiss)))</button>
            </div>
          </div>

          <main class="card">
            <div class="badge">\(e(L10n.text(.ulBadge)))</div>
            <div class="icon-wrap" aria-hidden="true">
              <svg viewBox="0 0 24 24" width="36" height="36" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
                <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/>
                <polyline points="17 8 12 3 7 8"/>
                <line x1="12" y1="3" x2="12" y2="15"/>
              </svg>
            </div>
            <h1 class="title">\(e(L10n.text(.ulTitle)))</h1>
            <p class="meta">\(e(L10n.text(.ulSubtitle)))</p>

            <input id="file-picker" class="file-input" type="file" multiple>
            <button type="button" class="btn-primary" id="pick-btn">
              <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                <line x1="12" y1="5" x2="12" y2="19"/>
                <line x1="5" y1="12" x2="19" y2="12"/>
              </svg>
              <span>\(e(L10n.text(.ulPickButton)))</span>
            </button>

            <section id="queue-wrap" class="queue-wrap hidden" aria-label="queue">
              <div class="queue-header">\(e(L10n.text(.ulQueueHeader)))</div>
              <div id="queue-list" class="queue-list"></div>
            </section>

            <div id="summary" class="summary hidden"></div>
            <p class="hint">\(e(L10n.text(.ulHint)))</p>
          </main>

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

              var T = {
                summary: \(jsString(L10n.text(.ulSummaryTemplate))),
                waiting: \(jsString(L10n.text(.ulWaiting))),
                cancel: \(jsString(L10n.text(.ulCancel))),
                retry: \(jsString(L10n.text(.ulRetry))),
                success: \(jsString(L10n.text(.ulSuccess))),
                savedAs: \(jsString(L10n.text(.ulSavedAsPrefix))),
                cancelled: \(jsString(L10n.text(.ulCancelled))),
                failed: \(jsString(L10n.text(.ulFailed))),
                netErr: \(jsString(L10n.text(.ulNetworkError))),
                interrupted: \(jsString(L10n.text(.ulInterrupted))),
                unnamed: \(jsString(L10n.text(.ulUnnamed)))
              };

              var UPLOAD_ENDPOINT = "/s/\(escapedToken)/upload";
              var STATUS_ENDPOINT = "/s/\(escapedToken)/status";
              var picker = document.getElementById("file-picker");
              var pickBtn = document.getElementById("pick-btn");
              var queueWrap = document.getElementById("queue-wrap");
              var queueList = document.getElementById("queue-list");
              var summaryEl = document.getElementById("summary");

              var items = [];
              var nextId = 1;
              var activeItem = null;

              setInterval(function () {
                if (document.hidden || activeItem) return;
                fetch(STATUS_ENDPOINT, { cache: "no-store" })
                  .then(function (r) { return r.ok ? r.json() : null; })
                  .then(function (data) {
                    if (data && data.mode && data.mode !== "receive") {
                      location.reload();
                    }
                  })
                  .catch(function () {});
              }, 2000);

              function formatBytes(bytes) {
                if (bytes < 1024) return bytes + " B";
                if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB";
                if (bytes < 1024 * 1024 * 1024) return (bytes / (1024 * 1024)).toFixed(2) + " MB";
                return (bytes / (1024 * 1024 * 1024)).toFixed(2) + " GB";
              }

              function updateSummary() {
                if (items.length === 0) {
                  summaryEl.classList.add("hidden");
                  queueWrap.classList.add("hidden");
                  return;
                }
                queueWrap.classList.remove("hidden");
                summaryEl.classList.remove("hidden");
                var doneCount = items.filter(function (it) { return it.status === "done"; }).length;
                summaryEl.textContent = T.summary.replace("{done}", doneCount).replace("{total}", items.length);
              }

              function renderItem(it) {
                if (!it.el) {
                  var card = document.createElement("div");
                  card.className = "item-card";

                  var top = document.createElement("div");
                  top.className = "item-top";

                  var info = document.createElement("div");
                  info.className = "item-info";

                  var nameEl = document.createElement("div");
                  nameEl.className = "item-name";
                  nameEl.textContent = it.file.name || T.unnamed;

                  var subEl = document.createElement("div");
                  subEl.className = "item-sub";

                  info.appendChild(nameEl);
                  info.appendChild(subEl);

                  var btn = document.createElement("button");
                  btn.type = "button";
                  btn.className = "item-btn";
                  btn.addEventListener("click", function () {
                    if (it.status === "queued" || it.status === "uploading") {
                      cancelItem(it);
                    } else if (it.status === "error" || it.status === "cancelled") {
                      it.status = "queued";
                      it.progress = 0;
                      it.errorText = "";
                      renderItem(it);
                      pumpQueue();
                    }
                  });

                  top.appendChild(info);
                  top.appendChild(btn);

                  var track = document.createElement("div");
                  track.className = "progress-track";
                  var fill = document.createElement("div");
                  fill.className = "progress-fill";
                  track.appendChild(fill);

                  card.appendChild(top);
                  card.appendChild(track);
                  queueList.appendChild(card);

                  it.el = card;
                  it.subEl = subEl;
                  it.btnEl = btn;
                  it.fillEl = fill;
                }

                it.subEl.className = "item-sub";
                it.fillEl.className = "progress-fill";
                it.btnEl.className = "item-btn";
                it.btnEl.style.display = "inline-block";

                if (it.status === "queued") {
                  it.subEl.textContent = formatBytes(it.file.size) + " · " + T.waiting;
                  it.btnEl.textContent = T.cancel;
                  it.btnEl.classList.add("danger");
                  it.fillEl.style.width = "0%";
                } else if (it.status === "uploading") {
                  var pct = Math.min(100, Math.round(it.progress));
                  var speedStr = it.speedMBps > 0 ? " · " + it.speedMBps.toFixed(2) + " MB/s" : "";
                  it.subEl.textContent = formatBytes(it.file.size) + " · " + pct + "%" + speedStr;
                  it.btnEl.textContent = T.cancel;
                  it.btnEl.classList.add("danger");
                  it.fillEl.style.width = pct + "%";
                } else if (it.status === "done") {
                  var renamed = it.savedName && it.savedName !== it.file.name
                    ? " · " + T.savedAs + it.savedName
                    : " · " + T.success;
                  it.subEl.textContent = formatBytes(it.file.size) + renamed;
                  it.subEl.classList.add("ok");
                  it.btnEl.style.display = "none";
                  it.fillEl.style.width = "100%";
                  it.fillEl.classList.add("done");
                } else if (it.status === "cancelled") {
                  it.subEl.textContent = formatBytes(it.file.size) + " · " + T.cancelled;
                  it.btnEl.textContent = T.retry;
                  it.fillEl.style.width = "0%";
                } else {
                  it.subEl.textContent = (it.errorText || T.failed);
                  it.subEl.classList.add("err");
                  it.btnEl.textContent = T.retry;
                  it.fillEl.style.width = Math.max(5, Math.round(it.progress)) + "%";
                  it.fillEl.classList.add("error");
                }

                updateSummary();
              }

              function cancelItem(it) {
                if (it.status === "queued") {
                  it.status = "cancelled";
                  renderItem(it);
                } else if (it.status === "uploading" && it.xhr) {
                  it.abortedByUser = true;
                  it.xhr.abort();
                }
              }

              function pumpQueue() {
                if (activeItem) return;
                var next = items.find(function (it) { return it.status === "queued"; });
                if (!next) {
                  updateSummary();
                  return;
                }
                startUpload(next);
              }

              function startUpload(it) {
                activeItem = it;
                it.status = "uploading";
                it.progress = 0;
                it.speedMBps = 0;
                it.abortedByUser = false;
                var startedAt = Date.now();
                renderItem(it);

                var xhr = new XMLHttpRequest();
                it.xhr = xhr;
                var encodedName = encodeURIComponent(it.file.name || "upload");
                xhr.open("POST", UPLOAD_ENDPOINT + "?filename=" + encodedName, true);
                xhr.setRequestHeader("Content-Type", "application/octet-stream");
                xhr.setRequestHeader("X-File-Name", encodedName);

                xhr.upload.onprogress = function (e) {
                  if (e.lengthComputable && e.total > 0) {
                    it.progress = (e.loaded / e.total) * 100;
                    var elapsedSec = Math.max(0.05, (Date.now() - startedAt) / 1000);
                    it.speedMBps = (e.loaded / (1024 * 1024)) / elapsedSec;
                    renderItem(it);
                  }
                };

                xhr.onload = function () {
                  it.xhr = null;
                  activeItem = null;
                  var parsed = null;
                  try { parsed = JSON.parse(xhr.responseText || "{}"); } catch (_) {}
                  if (xhr.status >= 200 && xhr.status < 300 && parsed && parsed.ok) {
                    it.status = "done";
                    it.progress = 100;
                    it.savedName = parsed.savedName || it.file.name;
                  } else {
                    it.status = "error";
                    it.errorText = (parsed && parsed.error) ? parsed.error : (T.failed + " (HTTP " + xhr.status + ")");
                  }
                  renderItem(it);
                  pumpQueue();
                };

                xhr.onerror = function () {
                  it.xhr = null;
                  activeItem = null;
                  it.status = "error";
                  it.errorText = T.netErr;
                  renderItem(it);
                  pumpQueue();
                };

                xhr.onabort = function () {
                  it.xhr = null;
                  activeItem = null;
                  it.status = it.abortedByUser ? "cancelled" : "error";
                  if (!it.abortedByUser) it.errorText = T.interrupted;
                  renderItem(it);
                  pumpQueue();
                };

                xhr.send(it.file);
              }

              pickBtn.addEventListener("click", function () {
                picker.click();
              });

              picker.addEventListener("change", function () {
                var files = picker.files;
                if (!files || files.length === 0) return;
                for (var i = 0; i < files.length; i++) {
                  var item = {
                    id: nextId++,
                    file: files[i],
                    status: "queued",
                    progress: 0,
                    speedMBps: 0,
                    savedName: "",
                    errorText: "",
                    xhr: null,
                    abortedByUser: false
                  };
                  items.push(item);
                  renderItem(item);
                }
                picker.value = "";
                pumpQueue();
              });
            })();
          </script>
        </body>
        </html>
        """
    }
}
