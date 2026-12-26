import AppKit
import SwiftUI

enum MenuBarIcon {
    /// Generates a crisp, resolution-independent macOS template image matching the C2
    /// scan-corners + download-arrow logo geometry. Adapts automatically to light and dark menu bars.
    static func templateImage(side: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let inset = rect.width * 0.09
            let box = rect.insetBy(dx: inset, dy: inset)
            let lineWidth = rect.width * 0.095

            let path = NSBezierPath()
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            path.lineJoinStyle = .round

            let a = box.minX
            let b = box.maxX
            let c = box.minY
            let d = box.maxY
            let arm = box.width * 0.25
            let cr = box.width * 0.13

            // Top-left scan corner
            path.move(to: NSPoint(x: a, y: d - arm))
            path.line(to: NSPoint(x: a, y: d - cr))
            path.curve(
                to: NSPoint(x: a + cr, y: d),
                controlPoint1: NSPoint(x: a, y: d),
                controlPoint2: NSPoint(x: a, y: d)
            )
            path.line(to: NSPoint(x: a + arm, y: d))

            // Top-right scan corner
            path.move(to: NSPoint(x: b - arm, y: d))
            path.line(to: NSPoint(x: b - cr, y: d))
            path.curve(
                to: NSPoint(x: b, y: d - cr),
                controlPoint1: NSPoint(x: b, y: d),
                controlPoint2: NSPoint(x: b, y: d)
            )
            path.line(to: NSPoint(x: b, y: d - arm))

            // Bottom-left scan corner
            path.move(to: NSPoint(x: a, y: c + arm))
            path.line(to: NSPoint(x: a, y: c + cr))
            path.curve(
                to: NSPoint(x: a + cr, y: c),
                controlPoint1: NSPoint(x: a, y: c),
                controlPoint2: NSPoint(x: a, y: c)
            )
            path.line(to: NSPoint(x: a + arm, y: c))

            // Bottom-right scan corner
            path.move(to: NSPoint(x: b - arm, y: c))
            path.line(to: NSPoint(x: b - cr, y: c))
            path.curve(
                to: NSPoint(x: b, y: c + cr),
                controlPoint1: NSPoint(x: b, y: c),
                controlPoint2: NSPoint(x: b, y: c)
            )
            path.line(to: NSPoint(x: b, y: c + arm))

            // Centered download arrow
            let midX = box.midX
            let stemTop = c + box.height * 0.72
            let stemBottom = c + box.height * 0.28
            let headY = c + box.height * 0.44
            let headHalfW = box.width * 0.18

            path.move(to: NSPoint(x: midX, y: stemTop))
            path.line(to: NSPoint(x: midX, y: stemBottom))
            path.move(to: NSPoint(x: midX - headHalfW, y: headY))
            path.line(to: NSPoint(x: midX, y: stemBottom))
            path.line(to: NSPoint(x: midX + headHalfW, y: headY))

            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }
}

extension Notification.Name {
    static let qrdropActivateExisting = Notification.Name("com.qrdrop.app.activateExisting")
}

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let shared = AppDelegate()

    static func main() {
        // Enforce single instance before spinning up UI or status item.
        if let bundleID = Bundle.main.bundleIdentifier {
            let currentPID = ProcessInfo.processInfo.processIdentifier
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != currentPID && !$0.isTerminated }
            if let existing = others.first {
                existing.activate(options: [.activateIgnoringOtherApps])
                DistributedNotificationCenter.default().postNotificationName(
                    .qrdropActivateExisting,
                    object: bundleID,
                    userInfo: nil,
                    deliverImmediately: true
                )
                return
            }
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = shared
        app.run()
    }

    private let shareState = ShareState()
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var isPresentingFilePicker = false
    private var activateObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = MenuBarIcon.templateImage(side: 18)
            button.image?.accessibilityDescription = "QRDrop"
            button.target = self
            button.action = #selector(togglePopover(_:))
        }
        self.statusItem = item

        popover.contentSize = NSSize(width: 340, height: 540)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: PopoverContentView(
                state: shareState,
                onOpenPicker: { [weak self] in
                    self?.presentFilePicker()
                },
                onOpenDirectoryPicker: { [weak self] in
                    self?.presentDirectoryPicker()
                }
            )
        )

        activateObserver = DistributedNotificationCenter.default().addObserver(
            forName: .qrdropActivateExisting,
            object: Bundle.main.bundleIdentifier,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.showPopover()
            }
        }

        // Wait briefly for Finder to finish launch focus handoff and NSStatusBar layout
        // so the `.transient` popover opens reliably and is not immediately dismissed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.showPopover(forceIfHidden: true)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPopover()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let observer = activateObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
            activateObserver = nil
        }
        shareState.stopSharing()
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard !isPresentingFilePicker else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    private func showPopover(forceIfHidden: Bool = false) {
        guard let button = statusItem?.button else { return }
        if forceIfHidden && button.window == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                self?.showPopover(forceIfHidden: false)
            }
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
        if let popWindow = popover.contentViewController?.view.window {
            popWindow.makeKeyAndOrderFront(nil)
            popWindow.orderFrontRegardless()
        }
    }

    private func presentFilePicker() {
        guard !isPresentingFilePicker else { return }
        isPresentingFilePicker = true

        // Hide the popover while the open panel is visible so it never blocks file browsing.
        let wasShown = popover.isShown
        if wasShown {
            popover.performClose(nil)
        }

        let panel = NSOpenPanel()
        panel.title = L10n.text(.pickSendPanelTitle)
        if let lastDir = shareState.lastSendDirectoryURL {
            panel.directoryURL = lastDir
        }
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true
        panel.center()

        NSApp.activate(ignoringOtherApps: true)
        let response = panel.runModal()
        let selectedURL = (response == .OK) ? panel.url : nil

        isPresentingFilePicker = false

        if let url = selectedURL {
            shareState.startSharing(url: url)
        }

        // Immediately bring the popover back so the QR code screen is visible with no extra click.
        if response == .OK || wasShown {
            showPopover()
            DispatchQueue.main.async { [weak self] in
                self?.showPopover()
            }
        }
    }

    private func presentDirectoryPicker() {
        guard !isPresentingFilePicker else { return }
        isPresentingFilePicker = true

        let wasShown = popover.isShown
        if wasShown {
            popover.performClose(nil)
        }

        let panel = NSOpenPanel()
        panel.title = L10n.text(.pickReceiveDirPanelTitle)
        panel.directoryURL = shareState.receiveDirectoryURL
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.center()

        NSApp.activate(ignoringOtherApps: true)
        let response = panel.runModal()
        let selectedURL = (response == .OK) ? panel.url : nil

        isPresentingFilePicker = false

        if let url = selectedURL {
            shareState.setReceiveDirectory(url)
        }

        if response == .OK || wasShown {
            showPopover()
            DispatchQueue.main.async { [weak self] in
                self?.showPopover()
            }
        }
    }
}
