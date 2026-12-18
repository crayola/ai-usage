import AppKit
import Combine
import ServiceManagement
import SwiftUI

@MainActor
private final class UsageAppDelegate: NSObject, NSApplicationDelegate {
    private let store = UsageStore()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var subscription: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "gauge.with.dots.needle.67percent", accessibilityDescription: "AI Usage")
            button.image?.isTemplate = true
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(menuClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        let controller = NSHostingController(rootView: UsageView(store: store) { [weak self] in self?.store.refresh() })
        controller.sizingOptions = [.preferredContentSize]
        popover.contentViewController = controller

        subscription = store.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async { self?.updateStatus() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake),
            name: NSWorkspace.didWakeNotification, object: nil)
        if !UserDefaults.standard.bool(forKey: "didSetUp") {
            UserDefaults.standard.set(true, forKey: "didSetUp")
            try? SMAppService.mainApp.register()
        }
        store.start()
        updateStatus()
    }

    /// Menu-bar title: the tightest quota's usage, tinted once it runs low.
    private func updateStatus() {
        guard let button = statusItem.button else { return }
        guard let tightest = store.snapshot?.tightest else {
            button.title = ""
            button.contentTintColor = nil
            button.toolTip = store.errorMessage ?? "AI Usage · all quotas idle"
            return
        }
        let used = tightest.window.used
        button.title = " \(Int(used.rounded()))%"
        button.contentTintColor = used >= 90 ? .systemRed : used >= 75 ? .systemOrange : nil
        button.toolTip = "Tightest: \(tightest.row) \(tightest.title), \(Int(used.rounded()))% used"
    }

    @objc private func menuClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            popover.performClose(nil)
            let menu = NSMenu()
            add("Refresh Now", action: #selector(refresh), to: menu).keyEquivalent = "r"
            let login = add("Open at Login", action: #selector(toggleLogin), to: menu)
            login.state = SMAppService.mainApp.status == .enabled ? .on : .off
            if SMAppService.mainApp.status == .requiresApproval { login.title = "Allow in Login Items…" }
            add("Open Project", action: #selector(openProject), to: menu)
            menu.addItem(.separator())
            add("Quit AI Usage", action: #selector(quit), to: menu).keyEquivalent = "q"
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem.button {
            store.refreshIfStale()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    @discardableResult private func add(_ title: String, action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func refresh() { store.refresh() }
    @objc private func wake() { store.refresh() }
    @objc private func toggleLogin() {
        switch SMAppService.mainApp.status {
        case .enabled: try? SMAppService.mainApp.unregister()
        case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
        default: try? SMAppService.mainApp.register()
        }
    }
    @objc private func openProject() {
        if let path = Bundle.main.object(forInfoDictionaryKey: "AIUsageProjectDirectory") as? String {
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        }
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

@main
private enum AIUsageMain {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--render-icon"), arguments.indices.contains(index + 1) {
            render(UsageAppIcon(), to: arguments[index + 1], scale: 1)
            return
        }
        if let index = arguments.firstIndex(of: "--render-preview"), arguments.indices.contains(index + 1) {
            // Deterministic UI preview: a fixed snapshot covering normal, ahead-of-pace, low, idle and error states.
            let now = Date(timeIntervalSince1970: 1_797_585_300)
            let json = """
            {"generated_at": 1797585300, "tools": [
              {"name": "Claude Code", "error": null,
               "rows": [{"label": "Claude Code",
                         "five_hour": {"used": 82, "resets_at": 1797586620, "length_seconds": 18000, "idle": false},
                         "weekly": {"used": 64, "resets_at": 1797742800, "length_seconds": 604800, "idle": false,
                                    "burn": [{"minutes": 30, "points": 1.4}, {"minutes": 60, "points": 3.2}, {"minutes": 360, "points": 11.6}, {"minutes": 1440, "points": 19.5}, {"minutes": 2880, "points": 31.0}, {"minutes": 4320, "points": 40.2}, {"minutes": 5760, "points": 48.0}, {"minutes": 7200, "points": 55.1}, {"minutes": 8640, "points": 61.3}]}}],
               "notes": [{"label": "Claude Code", "text": "Extra usage 40.09 / 300.00 EUR this month (13%)"}]},
              {"name": "Codex", "error": null,
               "rows": [{"label": "Codex",
                         "five_hour": {"used": 19, "resets_at": 1797602151, "length_seconds": 18000, "idle": false},
                         "weekly": {"used": 93, "resets_at": 1798047524, "length_seconds": 604800, "idle": false,
                                    "burn": [{"minutes": 30, "points": 0}, {"minutes": 60, "points": 2}, {"minutes": 360, "points": 31}, {"minutes": 1440, "points": 52}, {"minutes": 2880, "points": 70}, {"minutes": 4320, "points": 81}, {"minutes": 5760, "points": 88}, {"minutes": 7200, "points": 91}, {"minutes": 8640, "points": 93}]}}],
               "notes": [{"label": "Codex", "text": "57,818.96 credits · 1 free reset available"}]},
              {"name": "agy", "error": null,
               "rows": [{"label": "agy Gemini",
                         "five_hour": {"used": 1, "resets_at": 1797601900, "length_seconds": 18000, "idle": false},
                         "weekly": {"used": 27, "resets_at": 1798038307, "length_seconds": 604800, "idle": false,
                                    "burn": [{"minutes": 30, "points": 0}, {"minutes": 60, "points": 0}, {"minutes": 360, "points": 4}, {"minutes": 1440, "points": 9}, {"minutes": 2880, "points": null}, {"minutes": 4320, "points": null}, {"minutes": 5760, "points": null}, {"minutes": 7200, "points": null}, {"minutes": 8640, "points": null}]}},
                        {"label": "agy Claude/GPT",
                         "five_hour": {"used": 0, "resets_at": null, "length_seconds": 18000, "idle": true},
                         "weekly": {"used": 0, "resets_at": null, "length_seconds": 604800, "idle": true}}],
               "notes": []}
            ]}
            """
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            let snapshot = try! decoder.decode(UsageSnapshot.self, from: Data(json.utf8))
            render(UsageView(store: UsageStore(previewSnapshot: snapshot, previewDate: now)), to: arguments[index + 1], scale: 2)
            return
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = UsageAppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    @MainActor private static func render<Content: View>(_ view: Content, to path: String, scale: CGFloat) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        guard let image = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            fputs("Could not render image\n", stderr)
            exit(1)
        }
        do { try data.write(to: URL(fileURLWithPath: path)) }
        catch { fputs("\(error.localizedDescription)\n", stderr); exit(1) }
    }
}
