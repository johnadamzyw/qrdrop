import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PopoverContentView: View {
    @ObservedObject var state: ShareState
    var onOpenPicker: (() -> Void)? = nil
    var onOpenDirectoryPicker: (() -> Void)? = nil
    @State private var isDropTargeted = false
    @State private var didCopyURL = false

    var body: some View {
        VStack(spacing: 10) {
            headerBar
            modePicker

            if state.mode == .send {
                if state.isRunning, let item = state.sharedItem {
                    activeShareContent(item: item)
                } else {
                    dropZoneContent
                }
            } else {
                receiveContent
            }

            if let errorMessage = state.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            Spacer(minLength: 0)

            footerControls
        }
        .padding(14)
        .frame(width: 340, height: 540)
        .onAppear {
            state.refreshInterfaces()
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
    }

    // MARK: - Header & Mode Switcher

    private var headerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "qrcode")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.accentColor)
            Text("QRDrop")
                .font(.system(size: 15, weight: .semibold))

            Spacer()

            statusBadge
        }
    }

    private var modePicker: some View {
        Picker("传输模式", selection: Binding(
            get: { state.mode },
            set: { state.switchMode(to: $0) }
        )) {
            ForEach(TransferMode.allCases) { mode in
                Text(mode.rawValue).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var statusBadge: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)
            Text(state.statusText)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.secondary.opacity(0.12))
        .clipShape(Capsule())
    }

    private var statusColor: Color {
        if !state.isRunning {
            return .gray
        }
        return state.activeDownloads > 0 ? .green : .orange
    }

    // MARK: - Send Mode: Empty / Drop Zone

    private var dropZoneContent: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isDropTargeted ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06))
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.32),
                        style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1.25, dash: [6, 5])
                    )

                VStack(spacing: 12) {
                    Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : "square.and.arrow.up.on.square")
                        .font(.system(size: 36, weight: .light))
                        .foregroundColor(isDropTargeted ? .accentColor : .secondary)

                    VStack(spacing: 4) {
                        Text("拖入文件或文件夹")
                            .font(.system(size: 14, weight: .semibold))
                        Text("生成局域网二维码，手机扫码即下")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }

                    Button(action: openFilePicker) {
                        Label("选择文件 / 文件夹", systemImage: "folder.badge.plus")
                            .font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }
                .padding(20)
            }
            .frame(height: 330)
            .animation(.easeInOut(duration: 0.15), value: isDropTargeted)

            if state.availableInterfaces.isEmpty {
                Label("未检测到可用局域网 IPv4 网卡", systemImage: "wifi.slash")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }

    // MARK: - Send Mode: Active Sharing

    private func activeShareContent(item: SharedItem) -> some View {
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.accentColor)

                VStack(alignment: .leading, spacing: 1) {
                    Text(item.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(itemSummarySubtitle(item))
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button("更换") {
                    openFilePicker()
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11, weight: .medium))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Color.secondary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            qrCodeSection(size: 124)
            interfacePickerRow

            HStack(spacing: 0) {
                statCell(title: "活跃", value: "\(state.activeDownloads)")
                Divider().frame(height: 20)
                statCell(title: "下载次数", value: "\(state.downloadRecords.count)")
                Divider().frame(height: 20)
                statCell(title: "已传输", value: state.formattedTransferredBytes)
            }
            .padding(.vertical, 5)
            .background(Color.secondary.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            // Download Records List
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("下载记录 (\(state.downloadRecords.count))")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    if !state.downloadRecords.isEmpty {
                        Button("清空") {
                            state.clearDownloadRecords()
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.red)
                        .help("清空下载记录")
                    }
                }
                .padding(.horizontal, 2)

                if state.downloadRecords.isEmpty {
                    Text("手机扫码下载完成后会记录在这里")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color.secondary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else {
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(state.downloadRecords) { entry in
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.down.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundColor(.accentColor)
                                    Text(entry.name)
                                        .font(.system(size: 11, weight: .medium))
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                        .foregroundColor(.primary)
                                    if let badge = entry.badgeText {
                                        Text(badge)
                                            .font(.system(size: 9, weight: .semibold))
                                            .foregroundColor(.secondary)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(Color.secondary.opacity(0.15))
                                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                    }
                                    Spacer(minLength: 4)
                                    Text(entry.formattedSize)
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                        .monospacedDigit()
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.secondary.opacity(0.07))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                        }
                    }
                    .frame(height: 68)
                }
            }

            Button(role: .destructive, action: { state.stopSharing() }) {
                Label("停止分享", systemImage: "stop.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
    }

    // MARK: - Receive Mode

    private var receiveContent: some View {
        VStack(spacing: 7) {
            // Save Directory Bar
            HStack(spacing: 6) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.accentColor)

                Text(state.displayReceiveDirectoryPath)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(state.receiveDirectoryURL.path)

                Spacer(minLength: 4)

                Button("更改目录") {
                    openDirectoryPicker()
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11, weight: .medium))

                Button(action: openReceiveDirectoryInFinder) {
                    Image(systemName: "folder")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .help("在 Finder 中打开")
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Color.secondary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            if state.isRunning {
                qrCodeSection(size: 124)
                interfacePickerRow

                HStack(spacing: 0) {
                    statCell(title: "活跃", value: "\(state.activeDownloads)")
                    Divider().frame(height: 20)
                    statCell(title: "已接收数", value: "\(state.receivedFiles.count)")
                    Divider().frame(height: 20)
                    statCell(title: "已接收", value: state.formattedTransferredBytes)
                }
                .padding(.vertical, 5)
                .background(Color.secondary.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 32, weight: .light))
                        .foregroundColor(.secondary)
                    Text("接收服务未运行")
                        .font(.system(size: 13, weight: .semibold))
                    Button(action: { state.startReceiving() }) {
                        Label("开启接收服务", systemImage: "play.circle.fill")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 190)
                .background(Color.secondary.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            // Received Files List
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("本次已接收 (\(state.receivedFiles.count))")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    if !state.receivedFiles.isEmpty {
                        Button("清空") {
                            state.clearReceivedFiles()
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.red)
                        .help("仅清空列表记录，不会删除已保存的文件")
                    }
                }
                .padding(.horizontal, 2)

                if state.receivedFiles.isEmpty {
                    Text("手机扫码后上传的文件会显示在这里")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Color.secondary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else {
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(state.receivedFiles) { entry in
                                Button(action: { revealInFinder(entry.url) }) {
                                    HStack(spacing: 7) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 12))
                                            .foregroundColor(.green)
                                        Text(entry.name)
                                            .font(.system(size: 11, weight: .medium))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                            .foregroundColor(.primary)
                                        Spacer(minLength: 4)
                                        Text(entry.formattedSize)
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                            .monospacedDigit()
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(Color.secondary.opacity(0.07))
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .help("点击在 Finder 中定位")
                            }
                        }
                    }
                    .frame(height: 68)
                }
            }

            if state.isRunning {
                Button(role: .destructive, action: { state.stopSharing() }) {
                    Label("停止接收", systemImage: "stop.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
    }

    // MARK: - Shared QR & Interface Components

    @ViewBuilder
    private func qrCodeSection(size: CGFloat) -> some View {
        if let urlString = state.shareURLString,
           let qrImage = QRCodeGenerator.generateImage(from: urlString, scale: 8, quietZoneModules: 2) {
            Image(nsImage: qrImage)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .padding(5)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 4, y: 2)

            HStack(spacing: 6) {
                Text(urlString)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)

                Spacer(minLength: 2)

                Button(action: { copyURL(urlString) }) {
                    Image(systemName: didCopyURL ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .help("复制链接")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.secondary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        } else {
            VStack(spacing: 6) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 26))
                    .foregroundColor(.orange)
                Text("没有可用的 IPv4 网卡")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(height: size + 28)
        }
    }

    private var interfacePickerRow: some View {
        HStack(spacing: 6) {
            Text("网卡")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            Picker("网卡", selection: $state.selectedInterface) {
                ForEach(state.availableInterfaces) { iface in
                    Text(iface.displayName)
                        .tag(Optional(iface))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)

            Button(action: { state.refreshInterfaces() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .help("刷新网卡列表")
        }
    }

    private func itemSummarySubtitle(_ item: SharedItem) -> String {
        switch item {
        case .file:
            return item.formattedTotalSize
        case .folder(_, _, let files, _):
            return "\(files.count) 个文件 · \(item.formattedTotalSize)"
        }
    }

    private func statCell(title: String, value: String) -> some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(title)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Footer

    private var footerControls: some View {
        VStack(spacing: 6) {
            Divider()
            HStack {
                Toggle("空闲 10 分钟自动关闭服务", isOn: $state.autoCloseOnIdle)
                    .font(.system(size: 11))
                    .toggleStyle(.checkbox)

                Spacer()

                Button("退出") {
                    state.stopSharing()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Actions

    private func openFilePicker() {
        if let onOpenPicker {
            onOpenPicker()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = "选择要分享的文件或文件夹"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true

        if panel.runModal() == .OK, let url = panel.url {
            state.startSharing(url: url)
        }
    }

    private func openDirectoryPicker() {
        if let onOpenDirectoryPicker {
            onOpenDirectoryPicker()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = "选择接收文件的保存目录"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false

        if panel.runModal() == .OK, let url = panel.url {
            state.setReceiveDirectory(url)
        }
    }

    private func openReceiveDirectoryInFinder() {
        do {
            let dir = try UploadFileWriter.ensureDirectory(at: state.receiveDirectoryURL)
            NSWorkspace.shared.open(dir)
        } catch {
            NSWorkspace.shared.open(state.receiveDirectoryURL)
        }
    }

    private func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }

        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let resolvedURL: URL?
            if let data = item as? Data {
                resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
            } else if let url = item as? URL {
                resolvedURL = url
            } else if let str = item as? String {
                resolvedURL = URL(string: str)
            } else {
                resolvedURL = nil
            }

            guard let url = resolvedURL else { return }
            Task { @MainActor in
                state.startSharing(url: url)
            }
        }
        return true
    }

    private func copyURL(_ urlString: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(urlString, forType: .string)
        didCopyURL = true
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            didCopyURL = false
        }
    }
}
