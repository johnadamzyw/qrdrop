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

    private func showPopover() {
        guard let button = statusItem?.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
        popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
    }

    private func presentFilePicker() {
        guard !isPresentingFilePicker else { return }
        isPresentingFilePicker = true

        // Prevent macOS from dismissing the popover while NSOpenPanel is open.
        popover.behavior = .applicationDefined

        let panel = NSOpenPanel()
        panel.title = "选择要分享的文件或文件夹"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true

        NSApp.activate(ignoringOtherApps: true)
        let response = panel.runModal()
        let selectedURL = (response == .OK) ? panel.url : nil

        isPresentingFilePicker = false
        popover.behavior = .transient

        if let url = selectedURL {
            shareState.startSharing(url: url)
        }

        // Show the popover cleanly once the modal picker closes (keep focus on QR code).
        if response == .OK {
            showPopover()
        }
        DispatchQueue.main.async { [weak self] in
            self?.showPopover()
        }
    }

    private func presentDirectoryPicker() {
        guard !isPresentingFilePicker else { return }
        isPresentingFilePicker = true
        popover.behavior = .applicationDefined

        let panel = NSOpenPanel()
        panel.title = "选择接收文件的保存目录"
        panel.directoryURL = shareState.receiveDirectoryURL
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false

        NSApp.activate(ignoringOtherApps: true)
        let response = panel.runModal()
        let selectedURL = (response == .OK) ? panel.url : nil

        isPresentingFilePicker = false
        popover.behavior = .transient

        if let url = selectedURL {
            shareState.setReceiveDirectory(url)
        }

        if response == .OK {
            showPopover()
        }
        DispatchQueue.main.async { [weak self] in
            self?.showPopover()
        }
    }
}
