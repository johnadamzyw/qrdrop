import Foundation

enum UploadPageHTML {
    static func render(token: String) -> String {
        let escapedToken = LandingPageHTML.escapeHTML(token)
        return """
        <!DOCTYPE html>
        <html lang="zh-CN">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
          <meta name="color-scheme" content="light dark">
          <title>发送文件到 Mac - QRDrop</title>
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
              <p id="ua-title" class="ua-title">请在默认浏览器中打开</p>
              <p class="ua-desc">检测到当前处于微信或支付宝内置浏览器，可能限制大文件上传。<br>请点击右上角 <strong>···</strong> → <strong>在默认浏览器中打开</strong>。</p>
              <button type="button" class="ua-close" id="ua-dismiss">我知道了</button>
            </div>
          </div>

          <main class="card">
            <div class="badge">QRDrop · 局域网接收模式</div>
            <div class="icon-wrap" aria-hidden="true">
              <svg viewBox="0 0 24 24" width="36" height="36" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
                <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/>
                <polyline points="17 8 12 3 7 8"/>
                <line x1="12" y1="3" x2="12" y2="15"/>
              </svg>
            </div>
            <h1 class="title">发送文件到 Mac</h1>
            <p class="meta">支持照片、视频与任意文件，按顺序直传不经云端</p>

            <input id="file-picker" class="file-input" type="file" multiple>
            <button type="button" class="btn-primary" id="pick-btn">
              <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                <line x1="12" y1="5" x2="12" y2="19"/>
                <line x1="5" y1="12" x2="19" y2="12"/>
              </svg>
              <span>选择文件 / 照片</span>
            </button>

            <section id="queue-wrap" class="queue-wrap hidden" aria-label="上传队列">
              <div class="queue-header">传输列表（可继续点击上方按钮追加）</div>
              <div id="queue-list" class="queue-list"></div>
            </section>

            <div id="summary" class="summary hidden"></div>
            <p class="hint">文件将直接写入 Mac 接收目录，同名文件自动重命名防止覆盖</p>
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

              var UPLOAD_ENDPOINT = "/s/\(escapedToken)/upload";
              var picker = document.getElementById("file-picker");
              var pickBtn = document.getElementById("pick-btn");
              var queueWrap = document.getElementById("queue-wrap");
              var queueList = document.getElementById("queue-list");
              var summaryEl = document.getElementById("summary");

              var items = [];
              var nextId = 1;
              var activeItem = null;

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
                summaryEl.textContent = "已成功发送 " + doneCount + " / " + items.length + " 个文件";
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
                  nameEl.textContent = it.file.name || "未命名文件";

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
                  it.subEl.textContent = formatBytes(it.file.size) + " · 等待上传";
                  it.btnEl.textContent = "取消";
                  it.btnEl.classList.add("danger");
                  it.fillEl.style.width = "0%";
                } else if (it.status === "uploading") {
                  var pct = Math.min(100, Math.round(it.progress));
                  var speedStr = it.speedMBps > 0 ? " · " + it.speedMBps.toFixed(2) + " MB/s" : "";
                  it.subEl.textContent = formatBytes(it.file.size) + " · " + pct + "%" + speedStr;
                  it.btnEl.textContent = "取消";
                  it.btnEl.classList.add("danger");
                  it.fillEl.style.width = pct + "%";
                } else if (it.status === "done") {
                  var renamed = it.savedName && it.savedName !== it.file.name
                    ? " · 已保存为 " + it.savedName
                    : " · 发送成功";
                  it.subEl.textContent = formatBytes(it.file.size) + renamed;
                  it.subEl.classList.add("ok");
                  it.btnEl.style.display = "none";
                  it.fillEl.style.width = "100%";
                  it.fillEl.classList.add("done");
                } else if (it.status === "cancelled") {
                  it.subEl.textContent = formatBytes(it.file.size) + " · 已取消";
                  it.btnEl.textContent = "重试";
                  it.fillEl.style.width = "0%";
                } else {
                  it.subEl.textContent = (it.errorText || "上传失败");
                  it.subEl.classList.add("err");
                  it.btnEl.textContent = "重试";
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
                    it.errorText = (parsed && parsed.error) ? parsed.error : ("上传失败 (HTTP " + xhr.status + ")");
                  }
                  renderItem(it);
                  pumpQueue();
                };

                xhr.onerror = function () {
                  it.xhr = null;
                  activeItem = null;
                  it.status = "error";
                  it.errorText = "网络中断，请检查局域网连接";
                  renderItem(it);
                  pumpQueue();
                };

                xhr.onabort = function () {
                  it.xhr = null;
                  activeItem = null;
                  it.status = it.abortedByUser ? "cancelled" : "error";
                  if (!it.abortedByUser) it.errorText = "上传已中断";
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
