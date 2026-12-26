import Foundation

enum AppLanguage: String, CaseIterable, Sendable {
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en = "en"
    case ja = "ja"
    case ko = "ko"
    case es = "es"
    case fr = "fr"

    static func detect(from preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for raw in preferredLanguages {
            let lower = raw.lowercased()
            if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh-tw") || lower.hasPrefix("zh-hk") || lower.hasPrefix("zh-mo") {
                return .zhHant
            }
            if lower.hasPrefix("zh") {
                return .zhHans
            }
            if lower.hasPrefix("ja") {
                return .ja
            }
            if lower.hasPrefix("ko") {
                return .ko
            }
            if lower.hasPrefix("es") {
                return .es
            }
            if lower.hasPrefix("fr") {
                return .fr
            }
            if lower.hasPrefix("en") {
                return .en
            }
        }
        return .en
    }

    var htmlLang: String {
        switch self {
        case .zhHans: return "zh-CN"
        case .zhHant: return "zh-TW"
        case .en: return "en"
        case .ja: return "ja"
        case .ko: return "ko"
        case .es: return "es"
        case .fr: return "fr"
        }
    }
}

enum L10n {
    static var current: AppLanguage = AppLanguage.detect()

    static func text(_ key: Key, language: AppLanguage? = nil) -> String {
        let lang = language ?? current
        return table(for: key, lang: lang)
    }

    static func format(_ key: Key, language: AppLanguage? = nil, _ args: CVarArg...) -> String {
        String(format: text(key, language: language), arguments: args)
    }

    enum Key: Sendable {
        // Modes
        case modeSend
        case modeReceive
        case modePickerLabel

        // Status
        case statusStarting
        case statusAutoStopped
        case statusIdleSend
        case statusIdleReceive
        case statusWaitingSend
        case statusWaitingReceive
        case statusActiveSend
        case statusActiveReceive

        // Drop zone / Stopped
        case dropTitle
        case dropSubtitle
        case chooseFileOrFolder
        case resumeSend
        case noInterfaceWarning
        case receiveStoppedTitle
        case startReceive
        case change
        case saveToPrefix

        // Stats & Records
        case statActive
        case statDownloadCount
        case statSentBytes
        case statReceiveCount
        case statReceivedBytes
        case sendRecordsTitle
        case receiveRecordsTitle
        case clear
        case clearSendRecordsHelp
        case clearReceiveRecordsHelp
        case sendRecordsEmpty
        case receiveRecordsEmpty
        case revealInFinderHelp
        case badgePartial

        // Actions & Footer
        case stopSend
        case stopReceive
        case copyURLHelp
        case networkInterfaceLabel
        case nicEn0Label
        case refreshInterfacesHelp
        case autoCloseToggle
        case quit
        case startingService
        case noAvailableIPv4

        // Panels & Errors
        case pickSendPanelTitle
        case pickReceiveDirPanelTitle
        case errorCreateReceiveDir
        case errorInvalidReceiveDir
        case errorStartSend
        case errorStartServer
        case folderSummary

        // Landing Page (Download)
        case dlSingleBadge
        case dlFolderBadge
        case dlFileSizePrefix
        case dlSingleButton
        case dlSingleHint
        case dlFolderMeta
        case dlFolderZipButton
        case dlFolderListHeader
        case dlFolderEmpty
        case dlFolderHint

        // Upload Page
        case ulPageTitle
        case ulBadge
        case ulTitle
        case ulSubtitle
        case ulPickButton
        case ulQueueHeader
        case ulHint
        case ulSummaryTemplate
        case ulWaiting
        case ulCancel
        case ulRetry
        case ulSuccess
        case ulSavedAsPrefix
        case ulCancelled
        case ulFailed
        case ulNetworkError
        case ulInterrupted
        case ulUnnamed

        // WeChat / Alipay Overlay
        case uaTitle
        case uaDescDownload
        case uaDescUpload
        case uaDismiss
    }

    private static func table(for key: Key, lang: AppLanguage) -> String {
        switch key {
        // Modes
        case .modeSend:
            return pick(lang, "发送文件", "傳送檔案", "Send", "送信", "보내기", "Enviar", "Envoyer")
        case .modeReceive:
            return pick(lang, "接收文件", "接收檔案", "Receive", "受信", "받기", "Recibir", "Recevoir")
        case .modePickerLabel:
            return pick(lang, "传输模式", "傳輸模式", "Transfer Mode", "転送モード", "전송 모드", "Modo de transferencia", "Mode de transfert")

        // Status
        case .statusStarting:
            return pick(lang, "启动中…", "啟動中…", "Starting…", "起動中…", "시작 중…", "Iniciando…", "Démarrage…")
        case .statusAutoStopped:
            return pick(lang, "已因空闲自动关闭", "已因閒置自動關閉", "Auto-stopped (idle)", "自動停止（アイドル）", "자동 종료(유휴)", "Detenido por inactividad", "Arrêté (inactivité)")
        case .statusIdleSend:
            return pick(lang, "未在发送", "未在傳送", "Not sending", "送信停止中", "전송 안 함", "Sin enviar", "Envoi arrêté")
        case .statusIdleReceive:
            return pick(lang, "未在接收", "未在接收", "Not receiving", "受信停止中", "수신 안 함", "Sin recibir", "Réception arrêtée")
        case .statusWaitingSend:
            return pick(lang, "等待下载", "等待下載", "Waiting", "待機中", "대기 중", "Esperando", "En attente")
        case .statusWaitingReceive:
            return pick(lang, "等待上传", "等待上傳", "Waiting", "待機中", "대기 중", "Esperando", "En attente")
        case .statusActiveSend:
            return pick(lang, "正在发送 (%d)", "正在傳送 (%d)", "Sending (%d)", "送信中 (%d)", "보내는 중 (%d)", "Enviando (%d)", "Envoi (%d)")
        case .statusActiveReceive:
            return pick(lang, "正在接收 (%d)", "正在接收 (%d)", "Receiving (%d)", "受信中 (%d)", "받는 중 (%d)", "Recibiendo (%d)", "Réception (%d)")

        // Drop zone / Stopped
        case .dropTitle:
            return pick(lang, "拖入文件或文件夹", "拖入檔案或資料夾", "Drop a file or folder", "ファイル・フォルダをドロップ", "파일 또는 폴더 놓기", "Arrastra un archivo o carpeta", "Déposez un fichier ou dossier")
        case .dropSubtitle:
            return pick(lang, "生成局域网二维码，手机扫码即下", "產生區網 QR Code，手機掃碼即下", "Generate a local QR code to download", "QRコードでスマホからすぐダウンロード", "QR 코드로 휴대폰에서 바로 다운로드", "Genera un QR local para descargar", "Générez un QR local pour télécharger")
        case .chooseFileOrFolder:
            return pick(lang, "选择文件 / 文件夹", "選擇檔案 / 資料夾", "Choose File / Folder", "ファイル / フォルダを選択", "파일 / 폴더 선택", "Elegir archivo / carpeta", "Choisir fichier / dossier")
        case .resumeSend:
            return pick(lang, "恢复发送：%@", "恢復傳送：%@", "Resume: %@", "再開：%@", "다시 보내기: %@", "Reanudar: %@", "Reprendre : %@")
        case .noInterfaceWarning:
            return pick(lang, "未检测到可用局域网 IPv4 网卡", "未偵測到可用區網 IPv4 網卡", "No active LAN IPv4 interface found", "有効な LAN IPv4 インターフェースがありません", "활성 LAN IPv4 인터페이스 없음", "No hay interfaz IPv4 local activa", "Aucune interface IPv4 locale active")
        case .receiveStoppedTitle:
            return pick(lang, "未开启接收", "未開啟接收", "Receive is off", "受信オフ", "수신 꺼짐", "Recepción desactivada", "Réception désactivée")
        case .startReceive:
            return pick(lang, "开启接收", "開啟接收", "Start Receiving", "受信を開始", "수신 시작", "Iniciar recepción", "Démarrer la réception")
        case .change:
            return pick(lang, "更换", "更換", "Change", "変更", "변경", "Cambiar", "Changer")
        case .saveToPrefix:
            return pick(lang, "保存至：%@", "儲存至：%@", "Save to: %@", "保存先：%@", "저장 위치: %@", "Guardar en: %@", "Enregistrer : %@")

        // Stats & Records
        case .statActive:
            return pick(lang, "活跃", "作用中", "Active", "転送中", "활성", "Activos", "Actifs")
        case .statDownloadCount:
            return pick(lang, "下载数", "下載數", "Downloads", "DL数", "다운로드", "Descargas", "Téléch.")
        case .statSentBytes:
            return pick(lang, "已发送", "已傳送", "Sent", "送信済", "보냄", "Enviado", "Envoyé")
        case .statReceiveCount:
            return pick(lang, "接收数", "接收數", "Received", "受信数", "수신", "Recibidos", "Reçus")
        case .statReceivedBytes:
            return pick(lang, "已接收", "已接收", "Size", "受信済", "받음", "Recibido", "Reçu")
        case .sendRecordsTitle:
            return pick(lang, "发送记录 (%d)", "傳送紀錄 (%d)", "Sent (%d)", "送信履歴 (%d)", "보낸 기록 (%d)", "Enviados (%d)", "Envoyés (%d)")
        case .receiveRecordsTitle:
            return pick(lang, "接收记录 (%d)", "接收紀錄 (%d)", "Received (%d)", "受信履歴 (%d)", "받은 기록 (%d)", "Recibidos (%d)", "Reçus (%d)")
        case .clear:
            return pick(lang, "清空", "清除", "Clear", "クリア", "지우기", "Limpiar", "Effacer")
        case .clearSendRecordsHelp:
            return pick(lang, "清空发送记录", "清除傳送紀錄", "Clear sent history", "送信履歴をクリア", "보낸 기록 지우기", "Limpiar historial de envíos", "Effacer l'historique d'envoi")
        case .clearReceiveRecordsHelp:
            return pick(lang, "仅清空列表记录，不会删除已保存的文件", "僅清除清單紀錄，不會刪除已儲存的檔案", "Clears the list only; saved files stay on disk", "一覧のみクリア（保存済みファイルは削除されません）", "목록만 지우며 저장된 파일은 유지됩니다", "Solo limpia la lista; no borra archivos", "Efface la liste sans supprimer les fichiers")
        case .sendRecordsEmpty:
            return pick(lang, "手机扫码下载的文件会显示在这里", "手機掃碼下載的檔案會顯示在這裡", "Files downloaded via QR will appear here", "QRでダウンロードされたファイルを表示", "QR로 다운로드된 파일이 여기에 표시됩니다", "Los archivos descargados aparecerán aquí", "Les fichiers téléchargés apparaîtront ici")
        case .receiveRecordsEmpty:
            return pick(lang, "手机扫码上传的文件会显示在这里", "手機掃碼上傳的檔案會顯示在這裡", "Files uploaded from your phone appear here", "スマホから送信されたファイルを表示", "휴대폰에서 업로드한 파일이 여기에 표시됩니다", "Los archivos subidos aparecerán aquí", "Les fichiers reçus apparaîtront ici")
        case .revealInFinderHelp:
            return pick(lang, "点击在 Finder 中定位", "點擊在 Finder 中顯示", "Click to reveal in Finder", "クリックして Finder で表示", "클릭하여 Finder에서 보기", "Clic para mostrar en Finder", "Cliquer pour afficher dans le Finder")
        case .badgePartial:
            return pick(lang, "分段", "分段", "Part", "一部", "일부", "Parte", "Partie")

        // Actions & Footer
        case .stopSend:
            return pick(lang, "停止发送", "停止傳送", "Stop Sending", "送信を停止", "보내기 중지", "Detener envío", "Arrêter l'envoi")
        case .stopReceive:
            return pick(lang, "停止接收", "停止接收", "Stop Receiving", "受信を停止", "받기 중지", "Detener recepción", "Arrêter la réception")
        case .copyURLHelp:
            return pick(lang, "复制链接", "複製連結", "Copy link", "リンクをコピー", "링크 복사", "Copiar enlace", "Copier le lien")
        case .networkInterfaceLabel:
            return pick(lang, "网卡", "網卡", "Network", "NIC", "네트워크", "Red", "Réseau")
        case .nicEn0Label:
            return pick(lang, "en0 (Wi-Fi/以太网)", "en0 (Wi-Fi/乙太網路)", "en0 (Wi-Fi/Ethernet)", "en0 (Wi-Fi/有線)", "en0 (Wi-Fi/이더넷)", "en0 (Wi-Fi/Ethernet)", "en0 (Wi-Fi/Ethernet)")
        case .refreshInterfacesHelp:
            return pick(lang, "刷新网卡列表", "重新整理網卡清單", "Refresh interfaces", "一覧を更新", "목록 새로고침", "Actualizar interfaces", "Actualiser les interfaces")
        case .autoCloseToggle:
            return pick(lang, "空闲 10 分钟自动关闭服务", "閒置 10 分鐘自動關閉服務", "Auto-stop after 10 min idle", "10分間アイドルで自動停止", "10분 유휴 시 자동 종료", "Detener tras 10 min inactivo", "Arrêt auto après 10 min d'inactivité")
        case .quit:
            return pick(lang, "退出", "結束", "Quit", "終了", "종료", "Salir", "Quitter")
        case .startingService:
            return pick(lang, "正在启动服务…", "正在啟動服務…", "Starting server…", "サーバーを起動中…", "서버 시작 중…", "Iniciando servidor…", "Démarrage du serveur…")
        case .noAvailableIPv4:
            return pick(lang, "没有可用的 IPv4 网卡", "沒有可用的 IPv4 網卡", "No available IPv4 interface", "利用可能な IPv4 がありません", "사용 가능한 IPv4 없음", "No hay IPv4 disponible", "Aucune IPv4 disponible")

        // Panels & Errors
        case .pickSendPanelTitle:
            return pick(lang, "选择要发送的文件或文件夹", "選擇要傳送的檔案或資料夾", "Choose a file or folder to send", "送信するファイル・フォルダを選択", "보낼 파일 또는 폴더 선택", "Elige un archivo o carpeta para enviar", "Choisir un fichier ou dossier à envoyer")
        case .pickReceiveDirPanelTitle:
            return pick(lang, "选择要接收的保存目录", "選擇要接收的儲存目錄", "Choose save directory for received files", "受信ファイルの保存先を選択", "받은 파일 저장 폴더 선택", "Elige carpeta de destino", "Choisir le dossier de destination")
        case .errorCreateReceiveDir:
            return pick(lang, "无法创建接收目录：%@", "無法建立接收目錄：%@", "Cannot create folder: %@", "フォルダを作成できません：%@", "폴더를 생성할 수 없습니다: %@", "No se pudo crear la carpeta: %@", "Impossible de créer le dossier : %@")
        case .errorInvalidReceiveDir:
            return pick(lang, "无法使用该目录：%@", "無法使用該目錄：%@", "Cannot use folder: %@", "このフォルダは使用できません：%@", "이 폴더를 사용할 수 없습니다: %@", "No se puede usar la carpeta: %@", "Impossible d'utiliser ce dossier : %@")
        case .errorStartSend:
            return pick(lang, "无法开始发送：%@", "無法開始傳送：%@", "Cannot start sending: %@", "送信を開始できません：%@", "전송을 시작할 수 없습니다: %@", "No se pudo iniciar el envío: %@", "Impossible de démarrer l'envoi : %@")
        case .errorStartServer:
            return pick(lang, "启动局域网服务失败：%@", "啟動區網服務失敗：%@", "Failed to start local server: %@", "ローカルサーバー起動失敗：%@", "로컬 서버 시작 실패: %@", "Error al iniciar servidor local: %@", "Échec du démarrage du serveur : %@")
        case .folderSummary:
            return pick(lang, "%d 个文件 · %@", "%d 個檔案 · %@", "%d files · %@", "%d ファイル · %@", "%d개 파일 · %@", "%d archivos · %@", "%d fichiers · %@")

        // Landing Page (Download)
        case .dlSingleBadge:
            return pick(lang, "QRDrop · 局域网直传", "QRDrop · 區網直傳", "QRDrop · Local Transfer", "QRDrop · ローカル転送", "QRDrop · 로컬 전송", "QRDrop · Transferencia local", "QRDrop · Transfert local")
        case .dlFolderBadge:
            return pick(lang, "QRDrop · 文件夹发送", "QRDrop · 資料夾傳送", "QRDrop · Folder", "QRDrop · フォルダ送信", "QRDrop · 폴더 전송", "QRDrop · Carpeta", "QRDrop · Dossier")
        case .dlFileSizePrefix:
            return pick(lang, "文件大小：%@", "檔案大小：%@", "File size: %@", "サイズ：%@", "파일 크기: %@", "Tamaño: %@", "Taille : %@")
        case .dlSingleButton:
            return pick(lang, "立即下载文件", "立即下載檔案", "Download File", "ダウンロード", "파일 다운로드", "Descargar archivo", "Télécharger")
        case .dlSingleHint:
            return pick(lang, "连接同一局域网即可高速下载，不经任何云端服务器", "連線同一區網即可高速下載，不經任何雲端伺服器", "Direct LAN download · No cloud servers involved", "同一 LAN 内で高速ダウンロード（クラウド不使用）", "같은 LAN에서 고속 다운로드 · 클라우드 미경유", "Descarga directa por LAN sin nube", "Téléchargement LAN direct sans cloud")
        case .dlFolderMeta:
            return pick(lang, "共 %d 个文件 · 总计 %@", "共 %d 個檔案 · 總計 %@", "%d files · %@ total", "%d ファイル · 合計 %@", "총 %d개 파일 · %@", "%d archivos · %@ en total", "%d fichiers · %@ au total")
        case .dlFolderZipButton:
            return pick(lang, "一键打包下载全部 (ZIP)", "一鍵打包下載全部 (ZIP)", "Download All (ZIP)", "すべてまとめてダウンロード (ZIP)", "전체 다운로드 (ZIP)", "Descargar todo (ZIP)", "Tout télécharger (ZIP)")
        case .dlFolderListHeader:
            return pick(lang, "单独下载文件", "單獨下載檔案", "Individual Files", "個別ダウンロード", "개별 파일 다운로드", "Archivos individuales", "Fichiers individuels")
        case .dlFolderEmpty:
            return pick(lang, "此文件夹内暂无可下载文件", "此資料夾內暫無可下載檔案", "No files in this folder", "ファイルがありません", "파일이 없습니다", "No hay archivos en esta carpeta", "Aucun fichier dans ce dossier")
        case .dlFolderHint:
            return pick(lang, "ZIP 采用仅归档不压缩模式流式生成，下载更快更省资源", "ZIP 採用僅封裝不壓縮模式串流產生，下載更快更省資源", "ZIP is streamed uncompressed (Store mode) for faster downloads", "ZIPは無圧縮ストリーミングで高速生成されます", "ZIP은 무압축 스트리밍으로 빠르게 생성됩니다", "ZIP sin compresión en streaming para mayor rapidez", "ZIP sans compression en streaming pour plus de rapidité")

        // Upload Page
        case .ulPageTitle:
            return pick(lang, "发送文件到 Mac - QRDrop", "傳送檔案到 Mac - QRDrop", "Send Files to Mac - QRDrop", "Mac へ送信 - QRDrop", "Mac으로 보내기 - QRDrop", "Enviar archivos al Mac - QRDrop", "Envoyer au Mac - QRDrop")
        case .ulBadge:
            return pick(lang, "QRDrop · 局域网接收", "QRDrop · 區網接收", "QRDrop · Local Receive", "QRDrop · ローカル受信", "QRDrop · 로컬 수신", "QRDrop · Recepción local", "QRDrop · Réception locale")
        case .ulTitle:
            return pick(lang, "发送文件到 Mac", "傳送檔案到 Mac", "Send Files to Mac", "Mac へファイルを送信", "Mac으로 파일 보내기", "Enviar archivos al Mac", "Envoyer des fichiers au Mac")
        case .ulSubtitle:
            return pick(lang, "支持照片、视频与任意文件，按顺序直传不经云端", "支援相片、影片與任意檔案，依序直傳不經雲端", "Photos, videos & any files sent sequentially over LAN", "写真・動画・任意のファイルを LAN で直接送信", "사진, 동영상 및 모든 파일을 LAN으로 순차 전송", "Fotos, vídeos y archivos enviados en orden por LAN", "Photos, vidéos et fichiers envoyés en ordre par LAN")
        case .ulPickButton:
            return pick(lang, "选择文件 / 照片", "選擇檔案 / 相片", "Choose Files / Photos", "ファイル / 写真を選択", "파일 / 사진 선택", "Elegir archivos / fotos", "Choisir fichiers / photos")
        case .ulQueueHeader:
            return pick(lang, "传输列表（可继续点击上方按钮追加）", "傳輸清單（可繼續點擊上方按鈕追加）", "Queue (tap button above to add more)", "送信キュー（上のボタンで追加可能）", "전송 대기열(위 버튼으로 계속 추가)", "Cola (pulsa arriba para añadir más)", "File d'attente (ajoutez d'autres fichiers)")
        case .ulHint:
            return pick(lang, "文件将直接写入 Mac 接收目录，同名文件自动重命名防止覆盖", "檔案將直接寫入 Mac 接收目錄，同名檔案自動重新命名防止覆寫", "Saved directly to Mac · Duplicates are renamed automatically", "Mac へ直接保存・同名ファイルは自動でリネーム", "Mac에 직접 저장 · 중복 이름은 자동 변경", "Guardado directo en Mac sin sobrescribir", "Enregistré sur le Mac sans écraser")
        case .ulSummaryTemplate:
            return pick(lang, "已成功发送 {done} / {total} 个文件", "已成功傳送 {done} / {total} 個檔案", "Sent {done} / {total} files", "{done} / {total} 件送信完了", "{done} / {total}개 파일 전송 완료", "{done} / {total} archivos enviados", "{done} / {total} fichiers envoyés")
        case .ulWaiting:
            return pick(lang, "等待上传", "等待上傳", "Queued", "待機中", "대기 중", "En cola", "En attente")
        case .ulCancel:
            return pick(lang, "取消", "取消", "Cancel", "キャンセル", "취소", "Cancelar", "Annuler")
        case .ulRetry:
            return pick(lang, "重试", "重試", "Retry", "再試行", "다시 시도", "Reintentar", "Réessayer")
        case .ulSuccess:
            return pick(lang, "发送成功", "傳送成功", "Sent", "送信完了", "전송 완료", "Enviado", "Envoyé")
        case .ulSavedAsPrefix:
            return pick(lang, "已保存为 ", "已儲存為 ", "Saved as ", "保存名: ", "저장됨: ", "Guardado como ", "Enregistré : ")
        case .ulCancelled:
            return pick(lang, "已取消", "已取消", "Cancelled", "キャンセル済み", "취소됨", "Cancelado", "Annulé")
        case .ulFailed:
            return pick(lang, "上传失败", "上傳失敗", "Upload failed", "送信失敗", "업로드 실패", "Error al subir", "Échec de l'envoi")
        case .ulNetworkError:
            return pick(lang, "网络中断，请检查局域网连接", "網路中斷，請檢查區網連線", "Network error, check LAN connection", "通信エラー。LAN 接続を確認してください", "네트워크 오류. LAN 연결을 확인하세요", "Error de red, comprueba la conexión LAN", "Erreur réseau, vérifiez le réseau local")
        case .ulInterrupted:
            return pick(lang, "上传已中断", "上傳已中斷", "Upload interrupted", "送信が中断されました", "업로드 중단됨", "Subida interrumpida", "Envoi interrompu")
        case .ulUnnamed:
            return pick(lang, "未命名文件", "未命名檔案", "Unnamed file", "名称未設定ファイル", "이름 없는 파일", "Archivo sin nombre", "Fichier sans nom")

        // WeChat / Alipay Overlay
        case .uaTitle:
            return pick(lang, "请在默认浏览器中打开", "請在預設瀏覽器中開啟", "Open in Default Browser", "標準ブラウザで開いてください", "기본 브라우저에서 열어주세요", "Abrir en el navegador predeterminado", "Ouvrir dans le navigateur par défaut")
        case .uaDescDownload:
            return pick(
                lang,
                "检测到当前处于微信或支付宝内置浏览器，可能拦截文件下载。<br>请点击右上角 <strong>···</strong> → <strong>在默认浏览器中打开</strong>。",
                "偵測到目前處於微信或支付寶內建瀏覽器，可能攔截檔案下載。<br>請點擊右上角 <strong>···</strong> → <strong>在預設瀏覽器中開啟</strong>。",
                "WeChat / Alipay in-app browser detected. Downloads may be blocked.<br>Tap <strong>···</strong> in the top-right → <strong>Open in Browser</strong>.",
                "WeChat / Alipay 内ブラウザではダウンロードが制限される場合があります。<br>右上の <strong>···</strong> → <strong>ブラウザで開く</strong> を選択してください。",
                "WeChat / Alipay 내장 브라우저에서는 다운로드가 차단될 수 있습니다.<br>우측 상단 <strong>···</strong> → <strong>브라우저에서 열기</strong>를 탭하세요.",
                "Navegador integrado de WeChat / Alipay detectado.<br>Toca <strong>···</strong> arriba a la derecha → <strong>Abrir en navegador</strong>.",
                "Navigateur intégré WeChat / Alipay détecté.<br>Touchez <strong>···</strong> en haut à droite → <strong>Ouvrir dans le navigateur</strong>."
            )
        case .uaDescUpload:
            return pick(
                lang,
                "检测到当前处于微信或支付宝内置浏览器，可能限制大文件上传。<br>请点击右上角 <strong>···</strong> → <strong>在默认浏览器中打开</strong>。",
                "偵測到目前處於微信或支付寶內建瀏覽器，可能限制大檔案上傳。<br>請點擊右上角 <strong>···</strong> → <strong>在預設瀏覽器中開啟</strong>。",
                "WeChat / Alipay in-app browser detected. Large uploads may be limited.<br>Tap <strong>···</strong> in the top-right → <strong>Open in Browser</strong>.",
                "WeChat / Alipay 内ブラウザでは大きなファイルの送信が制限される場合があります。<br>右上の <strong>···</strong> → <strong>ブラウザで開く</strong> を選択してください。",
                "WeChat / Alipay 내장 브라우저에서는 대용량 업로드가 제한될 수 있습니다.<br>우측 상단 <strong>···</strong> → <strong>브라우저에서 열기</strong>를 탭하세요.",
                "Navegador integrado de WeChat / Alipay detectado.<br>Toca <strong>···</strong> arriba a la derecha → <strong>Abrir en navegador</strong>.",
                "Navigateur intégré WeChat / Alipay détecté.<br>Touchez <strong>···</strong> en haut à droite → <strong>Ouvrir dans le navigateur</strong>."
            )
        case .uaDismiss:
            return pick(lang, "我知道了", "我知道了", "Got it", "閉じる", "확인", "Entendido", "Compris")
        }
    }

    private static func pick(
        _ lang: AppLanguage,
        _ zhHans: String,
        _ zhHant: String,
        _ en: String,
        _ ja: String,
        _ ko: String,
        _ es: String,
        _ fr: String
    ) -> String {
        switch lang {
        case .zhHans: return zhHans
        case .zhHant: return zhHant
        case .en: return en
        case .ja: return ja
        case .ko: return ko
        case .es: return es
        case .fr: return fr
        }
    }
}
