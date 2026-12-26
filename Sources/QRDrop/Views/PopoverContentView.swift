import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PopoverContentView: View {
    @ObservedObject var state: ShareState
    var onOpenPicker: (() -> Void)? = nil
    @State private var isDropTargeted = false
    @State private var didCopyURL = false

    var body: some View {
        VStack(spacing: 12) {
            headerBar

            if state.isRunning, let item = state.sharedItem {
                activeShareContent(item: item)
            } else {
                dropZoneContent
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
        .frame(width: 340, height: 460)
        .onAppear {
            state.refreshInterfaces()
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
    }

    // MARK: - Header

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

    // MARK: - Empty / Drop Zone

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
            .frame(height: 290)
            .animation(.easeInOut(duration: 0.15), value: isDropTargeted)

            if state.availableInterfaces.isEmpty {
                Label("未检测到可用局域网 IPv4 网卡", systemImage: "wifi.slash")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }

    // MARK: - Active Sharing

    private func activeShareContent(item: SharedItem) -> some View {
        VStack(spacing: 10) {
            // Item Summary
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
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.secondary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            // QR Code Card
            if let urlString = state.shareURLString,
               let qrImage = QRCodeGenerator.generateImage(from: urlString, scale: 8, quietZoneModules: 2) {
                Image(nsImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 170, height: 170)
                    .padding(6)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .shadow(color: .black.opacity(0.08), radius: 4, y: 2)

                // Copyable URL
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
                .padding(.vertical, 5)
                .background(Color.secondary.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28))
                        .foregroundColor(.orange)
                    Text("没有可用的 IPv4 网卡")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(height: 190)
            }

            // Network Interface Selector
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

            // Live Transfer Stats
            HStack(spacing: 0) {
                statCell(title: "活跃下载", value: "\(state.activeDownloads)")
                Divider().frame(height: 22)
                statCell(title: "已传输", value: state.formattedTransferredBytes)
            }
            .padding(.vertical, 6)
            .background(Color.secondary.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            // Prominent Stop Button
            Button(role: .destructive, action: { state.stopSharing() }) {
                Label("停止分享", systemImage: "stop.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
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
