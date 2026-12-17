import AppKit
import SwiftUI
import MeowSpriteCore

@main
struct MeowSpriteMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = MeowSpriteAppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class MeowSpriteAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let coordinator = AppCoordinator()
    private var statusItem: NSStatusItem?
    private var dashboardWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(coordinator.settingsStore.settings.showDockIcon ? .regular : .accessory)

        coordinator.onStatusBarRefreshNeeded = { [weak self] in
            self?.refreshMenuBarTitleAndMenu()
        }
        coordinator.onOpenDashboardRequested = { [weak self] in
            self?.openDashboardWindow()
        }

        setupMenuBar()
        coordinator.start()

        // Greet user playfully on launch
        let lang = coordinator.settingsStore.settings.language
        let name = coordinator.settingsStore.settings.catName
        let hello = lang == .indonesian
            ? "Meow~ \(name) hadir di layar Mac kamu! Elus, klik, atau seret aku ya 🐾"
            : "Meow~ \(name) is here on your Mac! Pet, click, or pick me up anytime 🐾"
        coordinator.overlay.showSpeechBubble(SpeechBubblePayload(
            category: .catReaction,
            title: "🐱 \(name)",
            message: hello,
            animationState: .happyHop,
            durationSeconds: 6.5,
            canSnooze: false
        ))
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.stop()
        dashboardWindow?.close()
        dashboardWindow = nil
        statusItem = nil
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        refreshMenuBarTitleAndMenu()
    }

    private func refreshMenuBarTitleAndMenu() {
        guard let item = statusItem else { return }
        let s = coordinator.settingsStore.settings
        let lang = s.language

        // Show live Pomodoro or Quick Timer badge in Menu Bar when active
        if let pomo = coordinator.pomodoro.phase.formattedBadge {
            item.button?.title = "🐱 \(pomo)"
        } else if coordinator.reminderScheduler.quickTimer.isActive {
            item.button?.title = "🐱 \(coordinator.reminderScheduler.quickTimer.formattedRemaining)"
        } else if s.ghostMode {
            item.button?.title = "🐱👻"
        } else {
            item.button?.title = "🐱"
        }

        let menu = NSMenu()

        // Status header line
        let sys = coordinator.systemMonitor.latestStatus
        let batText = sys.battery.hasBattery ? "🔋\(sys.battery.percentage)%" : "⚡AC"
        let header = NSMenuItem(
            title: "\(s.catName) (\(s.catColor.shortName(language: lang))) • CPU \(Int(round(sys.cpuPercent)))% • \(batText)",
            action: nil,
            keyEquivalent: ""
        )
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        // Color submenu (Putih / Orange / Abu-abu Muda)
        let colorMenu = NSMenu()
        for color in CatColorTheme.allCases {
            let mi = NSMenuItem(title: color.displayName(language: lang), action: #selector(selectColor(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = color.rawValue
            mi.state = (s.catColor == color && s.activeCustomSpritePackID == nil) ? .on : .off
            colorMenu.addItem(mi)
        }
        let colorParent = NSMenuItem(title: lang == .indonesian ? "🎨 Warna Kucing" : "🎨 Cat Color", action: nil, keyEquivalent: "")
        colorParent.submenu = colorMenu
        menu.addItem(colorParent)

        // Movement Modes submenu
        let moveMenu = NSMenu()
        for mode in MovementMode.allCases {
            let mi = NSMenuItem(title: mode.displayName(language: lang), action: #selector(selectMovement(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = mode.rawValue
            mi.state = (s.movementMode == mode) ? .on : .off
            moveMenu.addItem(mi)
        }
        let moveParent = NSMenuItem(title: lang == .indonesian ? "🐾 Mode Pergerakan" : "🐾 Movement Mode", action: nil, keyEquivalent: "")
        moveParent.submenu = moveMenu
        menu.addItem(moveParent)

        // Smart Themes submenu
        let themeMenu = NSMenu()
        for preset in SmartThemePreset.allCases where preset != .custom {
            let mi = NSMenuItem(title: preset.displayName(language: lang), action: #selector(selectSmartTheme(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = preset.rawValue
            mi.state = (s.activeSmartTheme == preset) ? .on : .off
            themeMenu.addItem(mi)
        }
        let themeParent = NSMenuItem(title: "✨ Smart Themes", action: nil, keyEquivalent: "")
        themeParent.submenu = themeMenu
        menu.addItem(themeParent)

        menu.addItem(.separator())

        // Quick interactive controls
        let pomoTitle = coordinator.pomodoro.phase.isRunningPhase
            ? "⏹ " + LocalizationProvider.text("action.focus.stop", language: lang)
            : "⏱️ " + LocalizationProvider.text("action.focus.start", language: lang)
        let pomoItem = NSMenuItem(title: pomoTitle, action: #selector(togglePomodoro), keyEquivalent: "f")
        pomoItem.target = self
        menu.addItem(pomoItem)

        let feedItem = NSMenuItem(title: "🐟 " + LocalizationProvider.text("action.feed", language: lang), action: #selector(feedTreat), keyEquivalent: "")
        feedItem.target = self
        menu.addItem(feedItem)

        let quoteItem = NSMenuItem(title: "✨ " + LocalizationProvider.text("notif.quote.title", language: lang), action: #selector(showQuote), keyEquivalent: "")
        quoteItem.target = self
        menu.addItem(quoteItem)

        let laserItem = NSMenuItem(title: "🎯 " + LocalizationProvider.text("action.laser", language: lang), action: #selector(toggleLaser), keyEquivalent: "l")
        laserItem.target = self
        laserItem.state = s.laserToyMode ? .on : .off
        menu.addItem(laserItem)

        let ghostItem = NSMenuItem(title: "👻 " + LocalizationProvider.text("action.ghost", language: lang) + " (⌥⌘G)", action: #selector(toggleGhost), keyEquivalent: "")
        ghostItem.target = self
        ghostItem.state = s.ghostMode ? .on : .off
        menu.addItem(ghostItem)

        let hideTitle = coordinator.overlay.isHidden
            ? "👀 " + LocalizationProvider.text("action.show", language: lang)
            : "🙈 " + LocalizationProvider.text("action.hide", language: lang)
        let hideItem = NSMenuItem(title: hideTitle, action: #selector(toggleVisibility), keyEquivalent: "h")
        hideItem.target = self
        menu.addItem(hideItem)

        menu.addItem(.separator())

        let dashItem = NSMenuItem(title: "⚙️ " + LocalizationProvider.text("action.settings", language: lang), action: #selector(openDashboardWindow), keyEquivalent: ",")
        dashItem.target = self
        menu.addItem(dashItem)

        let quitItem = NSMenuItem(title: LocalizationProvider.text("action.quit", language: lang), action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
    }

    // MARK: - Dashboard Window

    @objc private func openDashboardWindow() {
        if let existing = dashboardWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "MeowSprite — Settings & Sprite Studio"
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: DashboardWindowView(coordinator: coordinator))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        dashboardWindow = window
    }

    func windowWillClose(_ notification: Notification) {
        if let closed = notification.object as? NSWindow, closed === dashboardWindow {
            dashboardWindow?.contentView = nil
            dashboardWindow = nil
        }
    }

    // MARK: - Menu Actions

    @objc private func selectColor(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let color = CatColorTheme(rawValue: raw) {
            coordinator.settingsStore.settings.catColor = color
            coordinator.settingsStore.settings.activeCustomSpritePackID = nil
        }
    }

    @objc private func selectMovement(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let mode = MovementMode(rawValue: raw) {
            coordinator.settingsStore.settings.movementMode = mode
            coordinator.settingsStore.settings.activeSmartTheme = .custom
        }
    }

    @objc private func selectSmartTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let preset = SmartThemePreset(rawValue: raw) {
            coordinator.settingsStore.applySmartTheme(preset)
        }
    }

    @objc private func togglePomodoro() { coordinator.togglePomodoro() }
    @objc private func feedTreat() { coordinator.overlay.feedFishTreat() }
    @objc private func showQuote() { coordinator.triggerQuoteNow() }
    @objc private func toggleLaser() { coordinator.settingsStore.settings.laserToyMode.toggle() }
    @objc private func toggleGhost() { coordinator.overlay.toggleGhostMode() }
    @objc private func toggleVisibility() {
        coordinator.overlay.toggleVisibility()
        refreshMenuBarTitleAndMenu()
    }
    @objc private func quitApp() { NSApp.terminate(nil) }
}
