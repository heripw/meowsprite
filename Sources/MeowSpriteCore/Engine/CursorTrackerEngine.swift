import Foundation
import CoreGraphics

public struct CursorInteractionOutput: Equatable, Sendable {
    /// Normalized look direction (-1...1). Positive dy means cursor is ABOVE cat in AppKit coordinates.
    public var lookVector: CGVector
    /// Distance from cat head center to cursor in screen points.
    public var distanceToCursor: Double
    /// True when user rubbed/petted back-and-forth across the cat's body.
    public var triggeredPetting: Bool
    /// True when cursor lingers within playful paw-batting range.
    public var shouldBatAtCursor: Bool
    /// Non-nil target horizontal offset when Polite Step-Aside triggers.
    public var politeDodgeOffsetX: Double?

    public init(
        lookVector: CGVector = .zero,
        distanceToCursor: Double = 999,
        triggeredPetting: Bool = false,
        shouldBatAtCursor: Bool = false,
        politeDodgeOffsetX: Double? = nil
    ) {
        self.lookVector = lookVector
        self.distanceToCursor = distanceToCursor
        self.triggeredPetting = triggeredPetting
        self.shouldBatAtCursor = shouldBatAtCursor
        self.politeDodgeOffsetX = politeDodgeOffsetX
    }
}

/// Pure geometry and gesture recognizer operating in AppKit screen coordinates (+Y is UP).
public final class CursorTrackerEngine {
    public var eyeTrackRadius: Double = 240.0
    public var batMinDistance: Double = 32.0
    public var batMaxDistance: Double = 98.0
    public var batHoverThresholdSeconds: Double = 0.35

    private var smoothedLook = CGVector.zero
    private var batHoverDuration: Double = 0.0

    // Petting rub detection state
    private struct HoverSample {
        let point: CGPoint
        let timestamp: TimeInterval
    }
    private var hoverSamples: [HoverSample] = []
    private var lastPetTriggerTime: TimeInterval = -10.0

    // Polite step-aside click samples
    private var nearClickTimestamps: [TimeInterval] = []
    private var lastClickPosition: CGPoint = .zero

    public init() {}

    public func reset() {
        smoothedLook = .zero
        batHoverDuration = 0.0
        hoverSamples.removeAll()
        nearClickTimestamps.removeAll()
    }

    /// Updates eye-tracking, proximity paw-batting, and rub-petting detection.
    /// - Parameters:
    ///   - cursor: Cursor position in AppKit screen coordinates (+Y up).
    ///   - catHeadCenter: Cat's head center in AppKit screen coordinates (+Y up).
    ///   - catHitRect: Cat's interactive hitbox in AppKit screen coordinates.
    ///   - deltaTime: Frame delta in seconds.
    ///   - timestamp: Monotonic timestamp in seconds.
    public func update(
        cursor: CGPoint,
        catHeadCenter: CGPoint,
        catHitRect: CGRect,
        deltaTime: Double,
        timestamp: TimeInterval
    ) -> CursorInteractionOutput {
        let dx = Double(cursor.x - catHeadCenter.x)
        let dy = Double(cursor.y - catHeadCenter.y)
        let dist = hypot(dx, dy)

        // 1. Smooth eye/head tracking vector (+dy means cursor is ABOVE cat)
        let targetLook: CGVector
        if dist <= eyeTrackRadius && dist > 1.0 {
            let intensity = min(1.0, dist / 90.0)
            targetLook = CGVector(
                dx: (dx / dist) * intensity,
                dy: (dy / dist) * intensity
            )
        } else {
            targetLook = .zero
        }

        let lerpFactor = min(1.0, max(0.05, deltaTime * 12.0))
        smoothedLook.dx += (targetLook.dx - smoothedLook.dx) * lerpFactor
        smoothedLook.dy += (targetLook.dy - smoothedLook.dy) * lerpFactor

        // 2. Paw-bat proximity check (hovering near cat without being directly on center)
        if dist >= batMinDistance && dist <= batMaxDistance && !catHitRect.contains(cursor) {
            batHoverDuration += deltaTime
        } else {
            batHoverDuration = max(0.0, batHoverDuration - deltaTime * 2.0)
        }
        let shouldBat = batHoverDuration >= batHoverThresholdSeconds

        // 3. Petting / Rubbing gesture inside cat hitbox
        let triggeredPetting = detectPetting(cursor: cursor, catHitRect: catHitRect, timestamp: timestamp)

        return CursorInteractionOutput(
            lookVector: smoothedLook,
            distanceToCursor: dist,
            triggeredPetting: triggeredPetting,
            shouldBatAtCursor: shouldBat,
            politeDodgeOffsetX: nil
        )
    }

    /// Registers an external mouse click (outside the cat) to determine if the cat should politely step aside.
    public func registerNearbyExternalClick(
        at point: CGPoint,
        catCenter: CGPoint,
        catHitRect: CGRect,
        politeStepAsideEnabled: Bool,
        timestamp: TimeInterval
    ) -> Double? {
        guard politeStepAsideEnabled, !catHitRect.contains(point) else { return nil }
        let dist = hypot(Double(point.x - catCenter.x), Double(point.y - catCenter.y))
        guard dist <= 95.0 else { return nil }

        nearClickTimestamps.append(timestamp)
        nearClickTimestamps.removeAll { timestamp - $0 > 2.5 }
        lastClickPosition = point

        if nearClickTimestamps.count >= 3 {
            nearClickTimestamps.removeAll()
            // Move away from where the user is clicking
            return point.x >= catCenter.x ? -150.0 : 150.0
        }
        return nil
    }

    private func detectPetting(cursor: CGPoint, catHitRect: CGRect, timestamp: TimeInterval) -> Bool {
        // Prune samples older than 1.8s
        hoverSamples.removeAll { timestamp - $0.timestamp > 1.8 }

        guard catHitRect.contains(cursor) else {
            return false
        }

        if let last = hoverSamples.last {
            let stepDist = hypot(Double(cursor.x - last.point.x), Double(cursor.y - last.point.y))
            if stepDist >= 4.0 {
                hoverSamples.append(HoverSample(point: cursor, timestamp: timestamp))
            }
        } else {
            hoverSamples.append(HoverSample(point: cursor, timestamp: timestamp))
        }

        guard hoverSamples.count >= 4, timestamp - lastPetTriggerTime >= 1.6 else {
            return false
        }

        var totalTravel: Double = 0.0
        var reversalsX = 0
        var lastSignX = 0

        for i in 1..<hoverSamples.count {
            let dx = Double(hoverSamples[i].point.x - hoverSamples[i - 1].point.x)
            let dy = Double(hoverSamples[i].point.y - hoverSamples[i - 1].point.y)
            totalTravel += hypot(dx, dy)
            if abs(dx) >= 6.0 {
                let signX = dx > 0 ? 1 : -1
                if lastSignX != 0 && signX != lastSignX {
                    reversalsX += 1
                }
                lastSignX = signX
            }
        }

        if reversalsX >= 2 || totalTravel >= 165.0 {
            lastPetTriggerTime = timestamp
            hoverSamples.removeAll()
            return true
        }
        return false
    }
}
