import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PopoverContentView: View {
    @ObservedObject var state: ShareState
    var onOpenPicker: (() -> Void)? = nil
    var onOpenDirectoryPicker: (() -> Void)? = nil
    @State private var isDropTargeted = false
    @State private var didCopyURL = false

    private enum Layout {
        static let width: CGFloat = 340
        static let height: CGFloat = 540
        static let padding: CGFloat = 14
        static let sectionSpacing: CGFloat = 8
        static let infoBarHeight: CGFloat = 44
        static let qrSize: CGFloat = 122
        static let urlBarHeight: CGFloat = 24
        static let interfaceRowHeight: CGFloat = 22
        static let statsBarHeight: CGFloat = 42
        static let recordsHeaderHeight: CGFloat = 16
        static let recordsListHeight: CGFloat = 68
    }

    var body: some View {
        VStack(spacing: Layout.sectionSpacing) {
            headerBar
            modePicker

            Group {
                if state.mode == .send {
                    if state.isSendActive, let item = state.sharedItem ?? state.lastSharedItem {
                        activeShareContent(item: item)
                    } else {
                        dropZoneContent
                    }
                } else {
                    receiveContent
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if let errorMessage = state.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            footerControls
        }
        .padding(Layout.padding)
        .frame(width: Layout.width, height: Layout.height)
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
        .frame(height: 22)
    }

    private var modePicker: some View {
        Picker(L10n.text(.modePickerLabel), selection: Binding(
            get: { state.mode },
            set: { state.switchMode(to: $0) }
        )) {
            ForEach(TransferMode.allCases) { mode in
                Text(mode.localizedTitle).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(height: 24)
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
                        Text(L10n.text(.dropTitle))
                            .font(.system(size: 14, weight: .semibold))
                            .multilineTextAlignment(.center)
                        Text(L10n.text(.dropSubtitle))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    Button(action: openFilePicker) {
                        Label(L10n.text(.chooseFileOrFolder), systemImage: "folder.badge.plus")
                            .font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    if let last = state.lastSharedItem {
                        Button(action: { state.resumeLastShare() }) {
                            Label(L10n.format(.resumeSend, last.displayName), systemImage: "play.circle")
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(20)
            }
            .frame(maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.15), value: isDropTargeted)

            if state.availableInterfaces.isEmpty {
                Label(L10n.text(.noInterfaceWarning), systemImage: "wifi.slash")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }

    // MARK: - Send Mode: Active Sharing

    private func activeShareContent(item: SharedItem) -> some View {
        VStack(spacing: Layout.sectionSpacing) {
            infoBar(
                icon: item.isDirectory ? "folder.fill" : "doc.fill",
                title: item.displayName,
                subtitle: itemSummarySubtitle(item),
                subtitleHelp: item.rootURL.path
            ) {
                Button(L10n.text(.change)) {
                    openFilePicker()
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11, weight: .medium))
            }

            qrCodeSection(size: Layout.qrSize)
            interfacePickerRow

            statsBar(
                middleTitle: L10n.text(.statDownloadCount),
                middleValue: "\(state.downloadRecords.count)",
                rightTitle: L10n.text(.statSentBytes),
                rightValue: state.formattedTransferredBytes
            )

            recordsSection(
                title: L10n.format(.sendRecordsTitle, state.downloadRecords.count),
                canClear: !state.downloadRecords.isEmpty,
                clearHelp: L10n.text(.clearSendRecordsHelp),
                onClear: { state.clearDownloadRecords() },
                emptyText: L10n.text(.sendRecordsEmpty),
                isEmpty: state.downloadRecords.isEmpty
            ) {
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

            Spacer(minLength: 0)

            Button(role: .destructive, action: { state.stopCurrentMode() }) {
                Label(L10n.text(.stopSend), systemImage: "stop.circle.fill")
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
        VStack(spacing: Layout.sectionSpacing) {
            infoBar(
                icon: "folder.fill",
                title: L10n.format(.saveToPrefix, state.receiveDirectoryURL.lastPathComponent),
                subtitle: state.displayReceiveDirectoryPath,
                subtitleHelp: state.receiveDirectoryURL.path
            ) {
                Button(L10n.text(.change)) {
                    openDirectoryPicker()
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11, weight: .medium))
            }

            if state.isReceiveActive {
                qrCodeSection(size: Layout.qrSize)
                interfacePickerRow

                statsBar(
                    middleTitle: L10n.text(.statReceiveCount),
                    middleValue: "\(state.receivedFiles.count)",
                    rightTitle: L10n.text(.statReceivedBytes),
                    rightValue: state.formattedTransferredBytes
                )
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 32, weight: .light))
                        .foregroundColor(.secondary)
                    Text(L10n.text(.receiveStoppedTitle))
                        .font(.system(size: 13, weight: .semibold))
                    Button(action: { state.startReceiving() }) {
                        Label(L10n.text(.startReceive), systemImage: "play.circle.fill")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity)
                .frame(height: Layout.qrSize + 10 + Layout.sectionSpacing + Layout.urlBarHeight + Layout.sectionSpacing + Layout.interfaceRowHeight + Layout.sectionSpacing + Layout.statsBarHeight)
                .background(Color.secondary.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            recordsSection(
                title: L10n.format(.receiveRecordsTitle, state.receivedFiles.count),
                canClear: !state.receivedFiles.isEmpty,
                clearHelp: L10n.text(.clearReceiveRecordsHelp),
                onClear: { state.clearReceivedFiles() },
                emptyText: L10n.text(.receiveRecordsEmpty),
                isEmpty: state.receivedFiles.isEmpty
            ) {
                ForEach(state.receivedFiles) { entry in
                    Button(action: { revealInFinder(entry.url) }) {
                        HStack(spacing: 6) {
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
                    .help(L10n.text(.revealInFinderHelp))
                }
            }

            Spacer(minLength: 0)

            if state.isReceiveActive {
                Button(role: .destructive, action: { state.stopCurrentMode() }) {
                    Label(L10n.text(.stopReceive), systemImage: "stop.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
    }

    // MARK: - Shared Symmetric Layout Components

    private func infoBar<Trailing: View>(
        icon: String,
        title: String,
        subtitle: String,
        subtitleHelp: String,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.accentColor)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(subtitleHelp)
            }

            Spacer(minLength: 6)

            trailing()
        }
        .padding(.horizontal, 10)
        .frame(height: Layout.infoBarHeight)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func statsBar(
        middleTitle: String,
        middleValue: String,
        rightTitle: String,
        rightValue: String
    ) -> some View {
        HStack(spacing: 0) {
            statCell(title: L10n.text(.statActive), value: "\(state.activeDownloads)")
            Divider().frame(height: 20)
            statCell(title: middleTitle, value: middleValue)
            Divider().frame(height: 20)
            statCell(title: rightTitle, value: rightValue)
        }
        .frame(height: Layout.statsBarHeight)
        .background(Color.secondary.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func recordsSection<Rows: View>(
        title: String,
        canClear: Bool,
        clearHelp: String,
        onClear: @escaping () -> Void,
        emptyText: String,
        isEmpty: Bool,
        @ViewBuilder rows: () -> Rows
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer()
                if canClear {
                    Button(L10n.text(.clear), action: onClear)
                        .buttonStyle(.borderless)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.red)
                        .help(clearHelp)
                }
            }
            .padding(.horizontal, 2)
            .frame(height: Layout.recordsHeaderHeight)

            if isEmpty {
                Text(emptyText)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .frame(height: Layout.recordsListHeight)
                    .background(Color.secondary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        rows()
                    }
                }
                .frame(height: Layout.recordsListHeight)
            }
        }
    }

    @ViewBuilder
    private func qrCodeSection(size: CGFloat) -> some View {
        if state.isStarting && !state.isRunning {
            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(.regular)
                Text(L10n.text(.startingService))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(height: size + 10 + Layout.sectionSpacing + Layout.urlBarHeight)
        } else if let urlString = state.shareURLString,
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
                .help(L10n.text(.copyURLHelp))
            }
            .padding(.horizontal, 8)
            .frame(height: Layout.urlBarHeight)
            .background(Color.secondary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        } else {
            VStack(spacing: 6) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 26))
                    .foregroundColor(.orange)
                Text(L10n.text(.noAvailableIPv4))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(height: size + 10 + Layout.sectionSpacing + Layout.urlBarHeight)
        }
    }

    private var interfacePickerRow: some View {
        HStack(spacing: 6) {
            Text(L10n.text(.networkInterfaceLabel))
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            Picker(L10n.text(.networkInterfaceLabel), selection: $state.selectedInterface) {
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
            .help(L10n.text(.refreshInterfacesHelp))
        }
        .frame(height: Layout.interfaceRowHeight)
    }

    private func itemSummarySubtitle(_ item: SharedItem) -> String {
        switch item {
        case .file:
            return item.formattedTotalSize
        case .folder(_, _, let files, _):
            return L10n.format(.folderSummary, files.count, item.formattedTotalSize)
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
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Footer

    private var footerControls: some View {
        VStack(spacing: 6) {
            Divider()
            HStack {
                Toggle(L10n.text(.autoCloseToggle), isOn: $state.autoCloseOnIdle)
                    .font(.system(size: 11))
                    .toggleStyle(.checkbox)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer()

                Button(L10n.text(.quit)) {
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
        panel.title = L10n.text(.pickSendPanelTitle)
        if let lastDir = state.lastSendDirectoryURL {
            panel.directoryURL = lastDir
        }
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
        panel.title = L10n.text(.pickReceiveDirPanelTitle)
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false

        if panel.runModal() == .OK, let url = panel.url {
            state.setReceiveDirectory(url)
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
