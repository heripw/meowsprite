import AppKit
import SwiftUI
import Combine
import MeowSpriteCore

@MainActor
public final class OverlayRenderModel: ObservableObject {
    @Published public var snapshot: CatEngineSnapshot
    @Published public var colorTheme: CatColorTheme
    @Published public var accessories: CatAccessoryConfig
    @Published public var catScale: Double
    @Published public var catOpacity: Double
    @Published public var ghostMode: Bool
    @Published public var activeBubble: SpeechBubblePayload?
    @Published public var pomodoroBadge: String?
    @Published public var language: AppLanguage
    @Published public var activeCustomPackID: UUID?

    public let particles = CatParticleSystem()

    public init(settings: AppSettings, snapshot: CatEngineSnapshot) {
        self.snapshot = snapshot
        self.colorTheme = settings.catColor
        self.accessories = settings.accessories
        self.catScale = settings.catScale
        self.catOpacity = settings.catOpacity
        self.ghostMode = settings.ghostMode
        self.language = settings.language
        self.activeCustomPackID = settings.activeCustomSpritePackID
    }
}

/// Interactive container hosted inside `CatOverlayPanel` (340 x 380 pt) that supports click, double-click,
/// right-click context menu, and scruff drag gestures directly on the cat.
struct CatOverlayHostView: View {
    @ObservedObject var model: OverlayRenderModel
    let customSpriteFrameProvider: ((UUID, CatAnimationState, Double) -> NSImage?)?
    let onSingleClick: () -> Void
    let onDoubleClick: () -> Void
    let onRightClick: (NSPoint) -> Void
    let onBeginDrag: () -> Void
    let onDragChanged: () -> Void
    let onEndDrag: () -> Void
    let onBubbleDismiss: () -> Void
    let onBubbleSnooze: (SpeechBubblePayload) -> Void
    let bubbleViewBuilder: ((SpeechBubblePayload, AppLanguage, @escaping () -> Void, @escaping () -> Void) -> AnyView)?

    @State private var isDraggingNow = false

    var body: some View {
        ZStack(alignment: .bottom) {
            // Optional active speech bubble anchored cleanly above the cat
            if let bubble = model.activeBubble, let builder = bubbleViewBuilder {
                builder(bubble, model.language, onBubbleDismiss, { onBubbleSnooze(bubble) })
                    .padding(.bottom, CGFloat(112.0 * model.catScale + 18.0))
                    .transition(.scale(scale: 0.85, anchor: .bottom).combined(with: .opacity))
            }

            // Built-in 60fps Chibi Cat OR active Custom Sprite Studio pack
            catVisual
                .frame(width: 240, height: 195)
                .opacity(model.ghostMode ? min(model.catOpacity, 0.48) : model.catOpacity)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    onDoubleClick()
                }
                .onTapGesture(count: 1) {
                    onSingleClick()
                }
                .gesture(
                    DragGesture(minimumDistance: 5)
                        .onChanged { _ in
                            if !isDraggingNow {
                                isDraggingNow = true
                                onBeginDrag()
                            }
                            onDragChanged()
                        }
                        .onEnded { _ in
                            if isDraggingNow {
                                isDraggingNow = false
                                onEndDrag()
                            }
                        }
                )
                .overlay(RightClickCatcherView(onRightClick: onRightClick))
        }
        .frame(width: 340, height: 380, alignment: .bottom)
        .background(Color.clear)
    }

    @ViewBuilder
    private var catVisual: some View {
        if let packID = model.activeCustomPackID,
           let provider = customSpriteFrameProvider,
           let customImage = provider(packID, model.snapshot.state, model.snapshot.phaseTime) {
            Image(nsImage: customImage)
                .resizable()
                .interpolation(model.accessories.pixelArtMode ? .none : .high)
                .aspectRatio(contentMode: .fit)
                .frame(width: CGFloat(104.0 * model.catScale), height: CGFloat(104.0 * model.catScale))
                .scaleEffect(x: model.snapshot.facing == .left ? -1 : 1, y: 1)
                .rotationEffect(model.snapshot.state == .draggedDangle ? Angle(radians: model.snapshot.dangleAngle) : .zero)
                .padding(.bottom, 12)
        } else {
            CatCharacterCanvasView(
                colorTheme: model.colorTheme,
                accessories: model.accessories,
                state: model.snapshot.state,
                facing: model.snapshot.facing,
                lookVector: model.snapshot.lookVector,
                dangleAngle: model.snapshot.dangleAngle,
                phaseTime: model.snapshot.phaseTime,
                scale: model.catScale,
                particles: model.particles,
                pomodoroBadge: model.pomodoroBadge
            )
        }
    }
}

/// Transparent AppKit helper to capture right-clicks without interfering with SwiftUI tap/drag gestures.
struct RightClickCatcherView: NSViewRepresentable {
    let onRightClick: (NSPoint) -> Void

    func makeNSView(context: Context) -> RightClickNSView {
        let view = RightClickNSView()
        view.onRightClick = onRightClick
        return view
    }

    func updateNSView(_ nsView: RightClickNSView, context: Context) {
        nsView.onRightClick = onRightClick
    }
}

final class RightClickNSView: NSView {
    var onRightClick: ((NSPoint) -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Only intercept right-click events; let left clicks/drags pass to SwiftUI
        if let event = NSApp.currentEvent, event.type == .rightMouseDown {
            return self
        }
        return nil
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightClick?(NSEvent.mouseLocation)
    }
}

@MainActor
public final class OverlayCoordinator: ObservableObject {
    public let settingsStore: AppSettingsStore
    public let engine: CatBehaviorEngine
    public let renderModel: OverlayRenderModel

    @Published public private(set) var isHidden: Bool = false

    private var panel: CatOverlayPanel?
    private var frameTimer: Timer?
    private var currentFPS: Int = 60
    private var lastFrameDate: Date = Date()
    private var globalClickMonitor: Any?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var settingsCancellable: AnyCancellable?
    private var bubbleDismissWorkItem: DispatchWorkItem?

    // Guest cat panel for Poke Friends (Phase 4)
    private var guestPanel: CatOverlayPanel?
    private var guestTimer: Timer?
    private var guestEndWorkItem: DispatchWorkItem?

    // Optional hooks wired by AppCoordinator in Phases 3–4
    public var onOpenDashboard: (() -> Void)?
    public var onTogglePomodoro: (() -> Void)?
    public var onTriggerQuote: (() -> Void)?
    public var onSnoozeBubble: ((SpeechBubblePayload) -> Void)?
    public var customSpriteFrameProvider: ((UUID, CatAnimationState, Double) -> NSImage?)?
    public var bubbleViewBuilder: ((SpeechBubblePayload, AppLanguage, @escaping () -> Void, @escaping () -> Void) -> AnyView)?

    private let panelSize = CGSize(width: 340, height: 380)

    public init(settingsStore: AppSettingsStore) {
        self.settingsStore = settingsStore
        let startBounds = OverlayCoordinator.targetScreenBounds(displayID: settingsStore.settings.selectedDisplayID)
        let startPos = CGPoint(x: startBounds.midX, y: startBounds.minY)
        self.engine = CatBehaviorEngine(initialPosition: startPos)
        self.renderModel = OverlayRenderModel(settings: settingsStore.settings, snapshot: engine.snapshot)

        settingsCancellable = settingsStore.$settings.sink { [weak self] newSettings in
            guard let self else { return }
            self.syncVisualSettings(newSettings)
        }
    }

    deinit {
        // Explicit synchronous cleanup safeguard
        frameTimer?.invalidate()
        guestTimer?.invalidate()
        if let m = globalClickMonitor { NSEvent.removeMonitor(m) }
        if let m = globalKeyMonitor { NSEvent.removeMonitor(m) }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m) }
    }

    public func start() {
        setupPanelIfNeeded()
        installEventMonitors()
        isHidden = false
        panel?.orderFrontRegardless()
        startFrameTimer(fps: 60)
    }

    public func stop() {
        frameTimer?.invalidate()
        frameTimer = nil
        bubbleDismissWorkItem?.cancel()
        bubbleDismissWorkItem = nil
        dismissGuestCat()
        removeEventMonitors()
        panel?.orderOut(nil)
        panel = nil
    }

    public func toggleVisibility() {
        if isHidden {
            isHidden = false
            setupPanelIfNeeded()
            panel?.orderFrontRegardless()
            startFrameTimer(fps: 60)
        } else {
            isHidden = true
            frameTimer?.invalidate()
            frameTimer = nil
            panel?.orderOut(nil)
        }
    }

    public func toggleGhostMode() {
        settingsStore.settings.ghostMode.toggle()
        panel?.ignoresMouseEvents = settingsStore.settings.ghostMode
    }

    public func showSpeechBubble(_ payload: SpeechBubblePayload) {
        let s = settingsStore.settings
        if s.suppressNonUrgentBubbles && !payload.category.isUrgent {
            return
        }
        bubbleDismissWorkItem?.cancel()
        renderModel.activeBubble = payload
        engine.triggerContextualAnimation(payload.animationState, duration: payload.durationSeconds)
        playFeedbackSoundIfEnabled(for: payload.category)

        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.dismissSpeechBubble()
            }
        }
        bubbleDismissWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + payload.durationSeconds, execute: item)
    }

    public func dismissSpeechBubble() {
        bubbleDismissWorkItem?.cancel()
        bubbleDismissWorkItem = nil
        renderModel.activeBubble = nil
        engine.clearContextualAnimation()
    }

    public func feedFishTreat() {
        let lang = settingsStore.settings.language
        let msg = lang == .indonesian
            ? "Nyam nyam! Ikan favorit \(settingsStore.settings.catName)! Terima kasih~ 🐟💕"
            : "Nom nom! \(settingsStore.settings.catName)'s favorite fish treat! Thank you~ 🐟💕"
        renderModel.particles.burst(kind: .heart, count: 8, origin: CGPoint(x: 120, y: 120))
        showSpeechBubble(SpeechBubblePayload(
            category: .catReaction,
            title: "🐟 \(settingsStore.settings.catName)",
            message: msg,
            animationState: .happyHop,
            durationSeconds: 4.5,
            canSnooze: false
        ))
    }

    public func updatePomodoroBadge(_ text: String?, isFocusing: Bool) {
        renderModel.pomodoroBadge = text
        engine.setFocusStudyMode(isFocusing)
    }

    /// Spawns a visiting friend's cat panel for Poke Friends (Phase 4).
    public func spawnVisitingCat(
        friendName: String,
        catName: String,
        catColor: CatColorTheme,
        accessories: CatAccessoryConfig,
        pose: CatAnimationState,
        message: String
    ) {
        dismissGuestCat()
        let bounds = OverlayCoordinator.targetScreenBounds(displayID: settingsStore.settings.selectedDisplayID)
        let mainPos = engine.position
        let startOnRight = mainPos.x < bounds.midX
        let startX = startOnRight ? bounds.maxX - 40 : bounds.minX + 40
        let targetX = max(bounds.minX + 90, min(bounds.maxX - 90, mainPos.x + (startOnRight ? 115 : -115)))
        let floorY = bounds.minY

        let guestEngine = CatBehaviorEngine(initialPosition: CGPoint(x: startX, y: floorY))
        var guestSettings = settingsStore.settings
        guestSettings.catColor = catColor
        guestSettings.accessories = accessories
        let guestModel = OverlayRenderModel(settings: guestSettings, snapshot: guestEngine.snapshot)
        guestModel.ghostMode = false

        let panelRect = CGRect(
            x: startX - panelSize.width * 0.5,
            y: floorY - 16,
            width: panelSize.width,
            height: panelSize.height
        )
        let gPanel = CatOverlayPanel(contentRect: panelRect)
        gPanel.ignoresMouseEvents = true
        let rootView = CatOverlayHostView(
            model: guestModel,
            customSpriteFrameProvider: nil,
            onSingleClick: {},
            onDoubleClick: {},
            onRightClick: { _ in },
            onBeginDrag: {},
            onDragChanged: {},
            onEndDrag: {},
            onBubbleDismiss: {},
            onBubbleSnooze: { _ in },
            bubbleViewBuilder: bubbleViewBuilder
        )
        gPanel.contentView = NSHostingView(rootView: rootView)
        gPanel.orderFrontRegardless()
        guestPanel = gPanel

        var currentX = Double(startX)
        var elapsed = 0.0
        var greeted = false
        let visitDuration = 14.0

        guestTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let gPanel = self.guestPanel else { return }
                let dt = 1.0 / 30.0
                elapsed += dt

                let phaseState: CatAnimationState
                let facing: CatFacingDirection
                if elapsed < 2.2 {
                    let t = min(1.0, elapsed / 2.2)
                    currentX = Double(startX) + (Double(targetX) - Double(startX)) * t
                    phaseState = .trot
                    facing = targetX >= startX ? .right : .left
                } else if elapsed < visitDuration - 2.0 {
                    currentX = Double(targetX)
                    phaseState = pose
                    facing = self.engine.position.x >= CGFloat(currentX) ? .right : .left
                    if !greeted {
                        greeted = true
                        guestModel.activeBubble = SpeechBubblePayload(
                            category: .pokeVisit,
                            title: "🐾 \(catName) (\(friendName))",
                            message: message,
                            animationState: pose,
                            durationSeconds: 10.0,
                            canSnooze: false
                        )
                        guestModel.particles.burst(kind: .heart, count: 6, origin: CGPoint(x: 120, y: 120))
                        self.engine.triggerContextualAnimation(.happyHop, duration: 3.0)
                    }
                } else {
                    guestModel.activeBubble = nil
                    let leaveT = min(1.0, (elapsed - (visitDuration - 2.0)) / 2.0)
                    currentX = Double(targetX) + (Double(startX) - Double(targetX)) * leaveT
                    phaseState = .trot
                    facing = startX >= targetX ? .right : .left
                }

                guestModel.snapshot = CatEngineSnapshot(
                    position: CGPoint(x: currentX, y: Double(floorY)),
                    facing: facing,
                    state: phaseState,
                    phaseTime: elapsed
                )
                guestModel.particles.update(deltaTime: dt, state: phaseState, origin: CGPoint(x: 120, y: 130))
                gPanel.setFrameOrigin(NSPoint(x: currentX - self.panelSize.width * 0.5, y: Double(floorY) - 16))

                if elapsed >= visitDuration {
                    self.dismissGuestCat()
                }
            }
        }
    }

    public func dismissGuestCat() {
        guestEndWorkItem?.cancel()
        guestEndWorkItem = nil
        guestTimer?.invalidate()
        guestTimer = nil
        guestPanel?.orderOut(nil)
        guestPanel = nil
    }

    // MARK: - Private Setup & Loop

    private func setupPanelIfNeeded() {
        guard panel == nil else { return }
        let frame = panelFrame(for: engine.position)
        let newPanel = CatOverlayPanel(contentRect: frame)
        let hostView = CatOverlayHostView(
            model: renderModel,
            customSpriteFrameProvider: { [weak self] packID, state, phase in
                self?.customSpriteFrameProvider?(packID, state, phase)
            },
            onSingleClick: { [weak self] in self?.handleSingleClick() },
            onDoubleClick: { [weak self] in self?.handleDoubleClick() },
            onRightClick: { [weak self] pt in self?.showContextMenu(at: pt) },
            onBeginDrag: { [weak self] in self?.handleBeginDrag() },
            onDragChanged: { [weak self] in self?.handleDragChanged() },
            onEndDrag: { [weak self] in self?.handleEndDrag() },
            onBubbleDismiss: { [weak self] in self?.dismissSpeechBubble() },
            onBubbleSnooze: { [weak self] bubble in
                self?.dismissSpeechBubble()
                self?.onSnoozeBubble?(bubble)
            },
            bubbleViewBuilder: bubbleViewBuilder
        )
        newPanel.contentView = NSHostingView(rootView: hostView)
        panel = newPanel
    }

    private func syncVisualSettings(_ s: AppSettings) {
        renderModel.colorTheme = s.catColor
        renderModel.accessories = s.accessories
        renderModel.catScale = s.catScale
        renderModel.catOpacity = s.catOpacity
        renderModel.ghostMode = s.ghostMode
        renderModel.language = s.language
        renderModel.activeCustomPackID = s.activeCustomSpritePackID
        if s.ghostMode {
            panel?.ignoresMouseEvents = true
        }
    }

    private func startFrameTimer(fps: Int) {
        guard !isHidden else { return }
        if frameTimer != nil && currentFPS == fps { return }
        frameTimer?.invalidate()
        currentFPS = fps
        lastFrameDate = Date()

        let interval = 1.0 / Double(max(12, min(60, fps)))
        frameTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepFrame()
            }
        }
    }

    private func stepFrame() {
        guard !isHidden, let panel else { return }
        let now = Date()
        let dt = min(0.08, max(0.004, now.timeIntervalSince(lastFrameDate)))
        lastFrameDate = now

        let settings = settingsStore.settings
        if settings.pauseInFullscreen && OverlayCoordinator.isFrontmostAppLikelyFullscreen() {
            panel.alphaValue = 0.0
            startFrameTimer(fps: 12)
            return
        } else if panel.alphaValue < 1.0 {
            panel.alphaValue = 1.0
        }

        let bounds = OverlayCoordinator.targetScreenBounds(displayID: settings.selectedDisplayID)
        let cursor = NSEvent.mouseLocation

        engine.tick(
            deltaTime: dt,
            cursorPosition: cursor,
            screenBounds: bounds,
            settings: settings,
            timestamp: ProcessInfo.processInfo.systemUptime
        )

        renderModel.snapshot = engine.snapshot
        renderModel.particles.update(deltaTime: dt, state: engine.state, origin: CGPoint(x: 120, y: 120))

        // Position transparent overlay window around cat feet
        let newOrigin = panelFrame(for: engine.position).origin
        if hypot(newOrigin.x - panel.frame.origin.x, newOrigin.y - panel.frame.origin.y) >= 0.5 {
            panel.setFrameOrigin(newOrigin)
        }

        // Dynamic click-through hit-testing (cat body rect OR active speech bubble rect)
        if settings.ghostMode {
            panel.ignoresMouseEvents = true
        } else {
            let catRect = engine.catHitRect(scale: settings.catScale).insetBy(dx: -8, dy: -8)
            var interactive = catRect.contains(cursor) || engine.isDragging
            if !interactive, renderModel.activeBubble != nil {
                let bubbleRect = CGRect(
                    x: engine.position.x - 165,
                    y: engine.position.y + CGFloat(100 * settings.catScale),
                    width: 330,
                    height: 155
                )
                interactive = bubbleRect.contains(cursor)
            }
            panel.ignoresMouseEvents = !interactive
        }

        // Adaptive FPS to keep idle CPU low
        let desiredFPS: Int
        if engine.isDragging || engine.state.isMoving || !renderModel.particles.particles.isEmpty ||
            hypot(Double(cursor.x - engine.position.x), Double(cursor.y - engine.position.y)) < 260 {
            desiredFPS = 60
        } else {
            desiredFPS = engine.state.preferredFPS
        }
        if desiredFPS != currentFPS {
            startFrameTimer(fps: desiredFPS)
        }
    }

    private func panelFrame(for footPosition: CGPoint) -> NSRect {
        NSRect(
            x: footPosition.x - panelSize.width * 0.5,
            y: footPosition.y - 16.0,
            width: panelSize.width,
            height: panelSize.height
        )
    }

    // MARK: - Mouse & Hotkey Interactions

    private func handleSingleClick() {
        if renderModel.activeBubble != nil {
            dismissSpeechBubble()
            return
        }
        let s = settingsStore.settings
        let msg = LocalizationProvider.randomMeowReaction(catName: s.catName, language: s.language)
        renderModel.particles.burst(kind: .heart, count: 4, origin: CGPoint(x: 120, y: 120))
        showSpeechBubble(SpeechBubblePayload(
            category: .catReaction,
            title: "🐱 \(s.catName)",
            message: msg,
            animationState: .happyHop,
            durationSeconds: 4.0,
            canSnooze: false
        ))
    }

    private func handleDoubleClick() {
        showContextMenu(at: NSEvent.mouseLocation)
    }

    private func handleBeginDrag() {
        engine.beginDrag(cursor: NSEvent.mouseLocation, scale: settingsStore.settings.catScale)
        startFrameTimer(fps: 60)
    }

    private func handleDragChanged() {
        let bounds = OverlayCoordinator.targetScreenBounds(displayID: settingsStore.settings.selectedDisplayID)
        engine.updateDrag(
            cursor: NSEvent.mouseLocation,
            deltaTime: 1.0 / 60.0,
            screenBounds: bounds,
            scale: settingsStore.settings.catScale
        )
    }

    private func handleEndDrag() {
        let bounds = OverlayCoordinator.targetScreenBounds(displayID: settingsStore.settings.selectedDisplayID)
        engine.endDrag(
            mode: settingsStore.settings.movementMode,
            screenBounds: bounds,
            scale: settingsStore.settings.catScale
        )
    }

    private func showContextMenu(at screenPoint: NSPoint) {
        let lang = settingsStore.settings.language
        let menu = NSMenu(title: "MeowSprite")

        let feedItem = NSMenuItem(title: "🐟 " + LocalizationProvider.text("action.feed", language: lang), action: #selector(menuFeedTreat), keyEquivalent: "")
        feedItem.target = self
        menu.addItem(feedItem)

        let quoteItem = NSMenuItem(title: "✨ " + LocalizationProvider.text("notif.quote.title", language: lang), action: #selector(menuTriggerQuote), keyEquivalent: "")
        quoteItem.target = self
        menu.addItem(quoteItem)

        let focusItem = NSMenuItem(title: "⏱️ " + LocalizationProvider.text("action.focus.start", language: lang), action: #selector(menuTogglePomodoro), keyEquivalent: "")
        focusItem.target = self
        menu.addItem(focusItem)

        menu.addItem(.separator())

        // Quick 3-color switcher
        for color in CatColorTheme.allCases {
            let item = NSMenuItem(
                title: color.displayName(language: lang),
                action: #selector(menuSelectColor(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = color.rawValue
            item.state = (settingsStore.settings.catColor == color) ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let laserItem = NSMenuItem(title: "🎯 " + LocalizationProvider.text("action.laser", language: lang), action: #selector(menuToggleLaser), keyEquivalent: "")
        laserItem.target = self
        laserItem.state = settingsStore.settings.laserToyMode ? .on : .off
        menu.addItem(laserItem)

        let ghostItem = NSMenuItem(title: "👻 " + LocalizationProvider.text("action.ghost", language: lang), action: #selector(menuToggleGhost), keyEquivalent: "")
        ghostItem.target = self
        ghostItem.state = settingsStore.settings.ghostMode ? .on : .off
        menu.addItem(ghostItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "⚙️ " + LocalizationProvider.text("action.settings", language: lang), action: #selector(menuOpenDashboard), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let hideItem = NSMenuItem(title: "🙈 " + LocalizationProvider.text("action.hide", language: lang), action: #selector(menuHideCat), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(hideItem)

        menu.popUp(positioning: nil, at: screenPoint, in: nil)
    }

    @objc private func menuFeedTreat() { feedFishTreat() }
    @objc private func menuTriggerQuote() { onTriggerQuote?() }
    @objc private func menuTogglePomodoro() { onTogglePomodoro?() }
    @objc private func menuToggleLaser() { settingsStore.settings.laserToyMode.toggle() }
    @objc private func menuToggleGhost() { toggleGhostMode() }
    @objc private func menuOpenDashboard() { onOpenDashboard?() }
    @objc private func menuHideCat() { toggleVisibility() }

    @objc private func menuSelectColor(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let color = CatColorTheme(rawValue: raw) {
            settingsStore.settings.catColor = color
            settingsStore.settings.activeCustomSpritePackID = nil
        }
    }

    private func installEventMonitors() {
        removeEventMonitors()

        // Global left-click monitor for Polite Step-Aside
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let s = self.settingsStore.settings
                let cursor = NSEvent.mouseLocation
                if let dodgeX = self.engine.cursorTracker.registerNearbyExternalClick(
                    at: cursor,
                    catCenter: self.engine.catHeadCenter(scale: s.catScale),
                    catHitRect: self.engine.catHitRect(scale: s.catScale),
                    politeStepAsideEnabled: s.politeStepAside,
                    timestamp: ProcessInfo.processInfo.systemUptime
                ) {
                    let bounds = OverlayCoordinator.targetScreenBounds(displayID: s.selectedDisplayID)
                    self.engine.applyPoliteDodge(offsetX: dodgeX, screenBounds: bounds, scale: s.catScale)
                }
            }
        }

        // Global & local Option+Command+G shortcut to toggle Ghost Mode
        let keyHandler: (NSEvent) -> Void = { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == [.option, .command], event.charactersIgnoringModifiers?.lowercased() == "g" {
                Task { @MainActor [weak self] in
                    self?.toggleGhostMode()
                }
            }
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: keyHandler)
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            keyHandler(event)
            return event
        }
    }

    private func removeEventMonitors() {
        if let m = globalClickMonitor { NSEvent.removeMonitor(m); globalClickMonitor = nil }
        if let m = globalKeyMonitor { NSEvent.removeMonitor(m); globalKeyMonitor = nil }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m); localKeyMonitor = nil }
    }

    private func playFeedbackSoundIfEnabled(for category: NotificationCategory) {
        guard !settingsStore.settings.muteSounds else { return }
        let soundName: NSSound.Name
        switch category {
        case .alarm, .pomodoro, .calendar:
            soundName = NSSound.Name("Glass")
        case .systemCPU, .systemBattery:
            soundName = NSSound.Name("Submarine")
        default:
            soundName = NSSound.Name("Pop")
        }
        NSSound(named: soundName)?.play()
    }

    // MARK: - Multi-Monitor & Fullscreen Helpers

    public static func availableScreens() -> [(id: UInt32, name: String)] {
        NSScreen.screens.enumerated().map { idx, screen in
            let num = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? UInt32(idx + 1)
            return (id: num, name: screen.localizedName)
        }
    }

    public static func targetScreenBounds(displayID: UInt32) -> CGRect {
        if displayID != 0 {
            for screen in NSScreen.screens {
                if let num = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value,
                   num == displayID {
                    return screen.visibleFrame
                }
            }
        }
        return (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    public static func isFrontmostAppLikelyFullscreen() -> Bool {
        guard let screen = NSScreen.main else { return false }
        // In macOS fullscreen spaces, the menu bar hides so visibleFrame.maxY approaches frame.maxY
        return abs(screen.frame.maxY - screen.visibleFrame.maxY) < 2.0 &&
               abs(screen.frame.minY - screen.visibleFrame.minY) < 2.0
    }
}
