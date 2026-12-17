import AppKit
import SwiftUI

/// Borderless, transparent, non-activating floating panel that never steals keyboard focus
/// and dynamically switches `ignoresMouseEvents` so areas outside the cat & active bubble are click-through.
@MainActor
public final class CatOverlayPanel: NSPanel {
    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        isMovable = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = true
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }
}
