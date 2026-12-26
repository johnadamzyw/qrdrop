import AppKit
import Combine
import Foundation
import Security

enum TransferMode: String, CaseIterable, Identifiable, Sendable {
    case send = "发送文件"
    case receive = "接收文件"

    var id: String { rawValue }
}

struct ReceivedFileEntry: Identifiable, Hashable, Sendable {
    let id: UUID
    let url: URL
    let name: String
    let size: Int64
    let receivedAt: Date

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

struct SentDownloadEntry: Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let size: Int64
    let isArchive: Bool
    let isPartial: Bool
    let downloadedAt: Date

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var badgeText: String? {
        if isArchive { return "ZIP" }
        if isPartial { return "分段" }
        return nil
    }
}

struct SharedFileEntry: Identifiable, Hashable, Sendable {
    let relativePath: String
    let size: Int64

    var id: String { relativePath }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var encodedURLPath: String {
        relativePath
            .split(separator: "/", omittingEmptySubsequences: false)
            .map { ContentDisposition.percentEncodePathSegment(String($0)) }
            .joined(separator: "/")
    }
}

enum SharedItem: Equatable, Sendable {
    case file(url: URL, name: String, size: Int64)
    case folder(url: URL, name: String, files: [SharedFileEntry], totalSize: Int64)

    var rootURL: URL {
        switch self {
        case .file(let url, _, _):
            return url
        case .folder(let url, _, _, _):
            return url
        }
    }

    var displayName: String {
        switch self {
        case .file(_, let name, _):
            return name
        case .folder(_, let name, _, _):
            return name
        }
    }

    var isDirectory: Bool {
        if case .folder = self { return true }
        return false
    }

    var totalSize: Int64 {
        switch self {
        case .file(_, _, let size):
            return size
        case .folder(_, _, _, let total):
            return total
        }
    }

    var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
}

@MainActor
final class ShareState: ObservableObject {
    static let idleTimeoutSeconds: TimeInterval = 10 * 60

    @Published private(set) var mode: TransferMode = .send
    @Published private(set) var sharedItem: SharedItem?
    @Published private(set) var receiveDirectoryURL: URL
    @Published private(set) var receivedFiles: [ReceivedFileEntry] = []
    @Published private(set) var downloadRecords: [SentDownloadEntry] = []
    @Published private(set) var token: String = ""
    @Published private(set) var port: UInt16 = 0
    @Published private(set) var isRunning: Bool = false
    @Published private(set) var activeDownloads: Int = 0
    @Published private(set) var totalBytesTransferred: Int64 = 0
    @Published private(set) var availableInterfaces: [NetworkInterface] = []
    @Published var selectedInterface: NetworkInterface?
    @Published private(set) var errorMessage: String?
    @Published private(set) var didAutoStopForIdle: Bool = false
    @Published var autoCloseOnIdle: Bool {
        didSet {
            UserDefaults.standard.set(autoCloseOnIdle, forKey: Self.autoCloseKey)
            if autoCloseOnIdle {
                lastActivityDate = Date()
            }
        }
    }

    private static let autoCloseKey = "QRDrop.autoCloseOnIdle"
    private static let receiveDirKey = "QRDrop.receiveDirectoryPath"
    private let server = FileShareServer()
    private var sleepActivity: NSObjectProtocol?
    private var idleTimer: Timer?
    private var lastActivityDate: Date = Date()
    private var terminationObserver: NSObjectProtocol?

    init() {
        if UserDefaults.standard.object(forKey: Self.autoCloseKey) == nil {
            self.autoCloseOnIdle = true
        } else {
            self.autoCloseOnIdle = UserDefaults.standard.bool(forKey: Self.autoCloseKey)
        }

        if let savedPath = UserDefaults.standard.string(forKey: Self.receiveDirKey), !savedPath.isEmpty {
            self.receiveDirectoryURL = URL(fileURLWithPath: savedPath, isDirectory: true)
        } else {
            let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
            self.receiveDirectoryURL = downloads.appendingPathComponent("QRDrop", isDirectory: true)
        }

        refreshInterfaces()

        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                self.stopSharing()
            }
        }
    }

    deinit {
        if let observer = terminationObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        idleTimer?.invalidate()
        if let activity = sleepActivity {
            ProcessInfo.processInfo.endActivity(activity)
        }
    }

    var shareURLString: String? {
        guard isRunning, port > 0, !token.isEmpty else { return nil }
        guard let host = selectedInterface?.ipAddress ?? availableInterfaces.first?.ipAddress else {
            return nil
        }
        return "http://\(host):\(port)/s/\(token)/"
    }

    var statusText: String {
        if !isRunning {
            if didAutoStopForIdle {
                return "已因空闲自动关闭"
            }
            return mode == .receive ? "接收已停止" : "未在分享"
        }
        if activeDownloads > 0 {
            return mode == .receive ? "正在接收 (\(activeDownloads))" : "正在传输 (\(activeDownloads))"
        }
        return mode == .receive ? "等待上传" : "等待扫码"
    }

    var formattedTransferredBytes: String {
        ByteCountFormatter.string(fromByteCount: totalBytesTransferred, countStyle: .file)
    }

    var displayReceiveDirectoryPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = receiveDirectoryURL.path
        if path.hasPrefix(home) {
            return "~" + String(path.dropFirst(home.count))
        }
        return path
    }

    func switchMode(to newMode: TransferMode) {
        guard mode != newMode else { return }
        stopSharing(preserveError: false, stopServer: true)
        mode = newMode
        didAutoStopForIdle = false
        errorMessage = nil

        if newMode == .receive {
            startReceiving()
        }
    }

    func setReceiveDirectory(_ url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        do {
            let canonical = try UploadFileWriter.ensureDirectory(at: url)
            receiveDirectoryURL = canonical
            UserDefaults.standard.set(canonical.path, forKey: Self.receiveDirKey)
            if mode == .receive && isRunning {
                startReceiving()
            }
        } catch {
            errorMessage = "无法使用该目录：\(error.localizedDescription)"
        }
    }

    func startReceiving() {
        errorMessage = nil
        didAutoStopForIdle = false
        mode = .receive
        stopSharing(preserveError: false, stopServer: false)
        refreshInterfaces()

        do {
            let canonicalDir = try UploadFileWriter.ensureDirectory(at: receiveDirectoryURL)
            receiveDirectoryURL = canonicalDir
            let newToken = Self.generateToken(length: 8)
            launchServer(mode: .receive(directoryURL: canonicalDir), sharedItem: nil, token: newToken)
        } catch {
            errorMessage = "无法创建接收目录：\(error.localizedDescription)"
            let server = self.server
            Task {
                await server.stop()
            }
        }
    }

    func refreshInterfaces() {
        let interfaces = NetworkInterfaceService.availableInterfaces()
        availableInterfaces = interfaces
        if let current = selectedInterface, interfaces.contains(current) {
            return
        }
        selectedInterface = NetworkInterfaceService.preferredInterface(from: interfaces)
    }

    func startSharing(url: URL) {
        errorMessage = nil
        didAutoStopForIdle = false
        mode = .send
        stopSharing(preserveError: false, stopServer: false)
        refreshInterfaces()

        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let item = try Self.inspectItem(at: url)
            let newToken = Self.generateToken(length: 8)
            launchServer(mode: .send(item), sharedItem: item, token: newToken)
        } catch {
            errorMessage = "无法开始分享：\(error.localizedDescription)"
            let server = self.server
            Task {
                await server.stop()
            }
        }
    }

    private func launchServer(mode serverMode: ServerMode, sharedItem: SharedItem?, token: String) {
        self.sharedItem = sharedItem
        self.token = token
        totalBytesTransferred = 0
        activeDownloads = 0
        lastActivityDate = Date()

        Task { [weak self] in
            guard let self else { return }
            do {
                let boundPort = try await self.server.start(
                    mode: serverMode,
                    token: token,
                    onEvent: { [weak self] event in
                        Task { @MainActor [weak self] in
                            self?.handleServerEvent(event)
                        }
                    }
                )
                guard self.token == token else {
                    await self.server.stop()
                    return
                }
                self.port = boundPort
                self.isRunning = true
                self.lastActivityDate = Date()
                self.beginSleepPrevention()
                self.startIdleMonitor()
            } catch {
                guard self.token == token else { return }
                self.isRunning = false
                self.port = 0
                self.sharedItem = nil
                self.token = ""
                self.errorMessage = "启动局域网服务失败：\(error.localizedDescription)"
                self.endSleepPrevention()
                self.stopIdleMonitor()
            }
        }
    }

    func stopSharing(preserveError: Bool = false, stopServer: Bool = true) {
        stopIdleMonitor()
        endSleepPrevention()

        let wasRunning = isRunning || sharedItem != nil || !token.isEmpty
        isRunning = false
        port = 0
        activeDownloads = 0
        sharedItem = nil
        token = ""
        if !preserveError {
            errorMessage = nil
        }

        if stopServer && wasRunning {
            let server = self.server
            Task {
                await server.stop()
            }
        }
    }

    func clearReceivedFiles() {
        receivedFiles.removeAll()
        if mode == .receive && activeDownloads == 0 {
            totalBytesTransferred = 0
        }
    }

    func clearDownloadRecords() {
        downloadRecords.removeAll()
        if mode == .send && activeDownloads == 0 {
            totalBytesTransferred = 0
        }
    }

    private func handleServerEvent(_ event: FileShareServerEvent) {
        lastActivityDate = Date()
        switch event {
        case .pageVisited:
            break
        case .downloadStarted:
            activeDownloads += 1
        case .bytesTransferred(let count):
            totalBytesTransferred += count
        case .downloadFinished:
            activeDownloads = max(0, activeDownloads - 1)
        case .fileDownloaded(let name, let bytes, let isArchive, let isPartial):
            let entry = SentDownloadEntry(
                id: UUID(),
                name: name,
                size: bytes,
                isArchive: isArchive,
                isPartial: isPartial,
                downloadedAt: Date()
            )
            downloadRecords.insert(entry, at: 0)
        case .fileReceived(let url, let name, let size):
            let entry = ReceivedFileEntry(
                id: UUID(),
                url: url,
                name: name,
                size: size,
                receivedAt: Date()
            )
            receivedFiles.insert(entry, at: 0)
        }
    }

    private func beginSleepPrevention() {
        guard sleepActivity == nil else { return }
        sleepActivity = ProcessInfo.processInfo.beginActivity(
            options: .idleSystemSleepDisabled,
            reason: "QRDrop file sharing"
        )
    }

    private func endSleepPrevention() {
        if let activity = sleepActivity {
            ProcessInfo.processInfo.endActivity(activity)
            sleepActivity = nil
        }
    }

    private func startIdleMonitor() {
        stopIdleMonitor()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard self.isRunning, self.autoCloseOnIdle, self.activeDownloads == 0 else { return }
                let idle = Date().timeIntervalSince(self.lastActivityDate)
                if idle >= Self.idleTimeoutSeconds {
                    self.didAutoStopForIdle = true
                    self.stopSharing()
                }
            }
        }
    }

    private func stopIdleMonitor() {
        idleTimer?.invalidate()
        idleTimer = nil
    }

    nonisolated static func generateToken(length: Int = 8) -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        var bytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        if status == errSecSuccess {
            return String(bytes.map { alphabet[Int($0) % alphabet.count] })
        }
        return String((0..<length).map { _ in alphabet.randomElement()! })
    }

    nonisolated static func inspectItem(at url: URL) throws -> SharedItem {
        let canonical = PathSecurity.canonicalRootURL(url)
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false

        guard fileManager.fileExists(atPath: canonical.path, isDirectory: &isDirectory) else {
            throw NSError(
                domain: "QRDrop",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "找不到指定的文件或文件夹"]
            )
        }

        if !isDirectory.boolValue {
            let attributes = try fileManager.attributesOfItem(atPath: canonical.path)
            let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            return .file(url: canonical, name: canonical.lastPathComponent, size: size)
        }

        let files = try enumerateFiles(in: canonical, fileManager: fileManager)
        let totalSize = files.reduce(Int64(0)) { $0 + $1.size }
        return .folder(url: canonical, name: canonical.lastPathComponent, files: files, totalSize: totalSize)
    }

    nonisolated private static func enumerateFiles(
        in rootURL: URL,
        fileManager: FileManager
    ) throws -> [SharedFileEntry] {
        let canonicalRoot = PathSecurity.canonicalRootURL(rootURL)
        let rootPrefix = canonicalRoot.path.hasSuffix("/")
            ? canonicalRoot.path
            : canonicalRoot.path + "/"

        guard let enumerator = fileManager.enumerator(
            at: canonicalRoot,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey],
            options: []
        ) else {
            return []
        }

        var entries: [SharedFileEntry] = []

        for case let itemURL as URL in enumerator {
            let name = itemURL.lastPathComponent
            if name == ".DS_Store" {
                continue
            }

            let values = try? itemURL.resourceValues(
                forKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey]
            )

            // Do not follow symlinks that escape the root folder when building the listing.
            if values?.isSymbolicLink == true {
                let resolved = itemURL.standardizedFileURL.resolvingSymlinksInPath()
                if !resolved.path.hasPrefix(rootPrefix) {
                    continue
                }
                // Check resolved target attributes without recursing endlessly.
                var isDir: ObjCBool = false
                if fileManager.fileExists(atPath: resolved.path, isDirectory: &isDir), !isDir.boolValue {
                    let attrs = try? fileManager.attributesOfItem(atPath: resolved.path)
                    let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
                    let relative = relativePath(of: itemURL, under: canonicalRoot)
                    entries.append(SharedFileEntry(relativePath: relative, size: size))
                }
                continue
            }

            guard values?.isRegularFile == true else { continue }

            let size = Int64(values?.fileSize ?? 0)
            let relative = relativePath(of: itemURL, under: canonicalRoot)
            entries.append(SharedFileEntry(relativePath: relative, size: size))
        }

        return entries.sorted { $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending }
    }

    nonisolated private static func relativePath(of itemURL: URL, under rootURL: URL) -> String {
        let canonicalRoot = PathSecurity.canonicalRootURL(rootURL).path.precomposedStringWithCanonicalMapping
        let rootPath = canonicalRoot.hasSuffix("/") ? canonicalRoot : canonicalRoot + "/"
        let resolvedParent = itemURL.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath()
        let fullPath = resolvedParent.appendingPathComponent(itemURL.lastPathComponent).path.precomposedStringWithCanonicalMapping
        if fullPath.hasPrefix(rootPath) {
            return String(fullPath.dropFirst(rootPath.count))
        }
        return itemURL.lastPathComponent
    }
}
