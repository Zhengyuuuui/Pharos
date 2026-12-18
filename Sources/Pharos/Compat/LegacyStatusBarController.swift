import AppKit
import Combine
import SwiftUI

/// AppKit status item + NSPopover host used on macOS 12 Monterey where SwiftUI's `MenuBarExtra` is unavailable.
@MainActor
final class LegacyStatusBarController: NSObject {
    private(set) static weak var shared: LegacyStatusBarController?

    private let store: ProjectStore
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private var cancellables: Set<AnyCancellable> = []

    init(store: ProjectStore) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.popover = NSPopover()
        super.init()

        Self.shared = self
        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: 340, height: 500)
        popover.contentViewController = NSHostingController(
            rootView: PopoverView().environmentObject(store)
        )

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(toggleAction(_:))
        }

        observeState()
        updateIcon()
    }

    @objc private func toggleAction(_ sender: AnyObject?) {
        toggle()
    }

    func toggle() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func observeState() {
        store.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in self?.updateIcon() }
            }
            .store(in: &cancellables)

        MenuBarSettings.shared.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in self?.updateIcon() }
            }
            .store(in: &cancellables)

        BatteryStore.shared.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in self?.updateIcon() }
            }
            .store(in: &cancellables)
    }

    private func updateIcon() {
        let image = MenuBarCompositeRenderer.currentImage(
            store: store,
            settings: MenuBarSettings.shared,
            battery: BatteryStore.shared
        )
        statusItem.button?.image = image
    }
}

@MainActor
enum LegacyAppRunner {
    private static var delegate: AppDelegate?
    private static var statusBar: LegacyStatusBarController?

    static func run() -> Never {
        LegacyDefaults.migrate()
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let del = AppDelegate()
        delegate = del
        app.delegate = del
        statusBar = LegacyStatusBarController(store: del.store)
        app.run()
        exit(0)
    }
}
