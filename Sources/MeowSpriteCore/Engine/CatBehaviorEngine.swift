import Foundation
import CoreGraphics

public struct CatEngineSnapshot: Equatable, Sendable {
    public var position: CGPoint
    public var velocity: CGVector
    public var facing: CatFacingDirection
    public var state: CatAnimationState
    public var lookVector: CGVector
    public var dangleAngle: Double
    public var phaseTime: Double
    public var isDragging: Bool
    public var isSleeping: Bool

    public init(
        position: CGPoint,
        velocity: CGVector = .zero,
        facing: CatFacingDirection = .right,
        state: CatAnimationState = .idleSit,
        lookVector: CGVector = .zero,
        dangleAngle: Double = 0.0,
        phaseTime: Double = 0.0,
        isDragging: Bool = false,
        isSleeping: Bool = false
    ) {
        self.position = position
        self.velocity = velocity
        self.facing = facing
        self.state = state
        self.lookVector = lookVector
        self.dangleAngle = dangleAngle
        self.phaseTime = phaseTime
        self.isDragging = isDragging
        self.isSleeping = isSleeping
    }
}

/// Pure macOS AppKit-coordinate (+Y UP) state machine & physics engine for the desktop cat.
public final class CatBehaviorEngine {
    public private(set) var position: CGPoint
    public private(set) var velocity: CGVector = .zero
    public private(set) var facing: CatFacingDirection = .right
    public private(set) var state: CatAnimationState = .idleSit
    public private(set) var lookVector: CGVector = .zero
    public private(set) var dangleAngle: Double = 0.0
    public private(set) var phaseTime: Double = 0.0
    public private(set) var isDragging: Bool = false

    public let cursorTracker = CursorTrackerEngine()

    private var stateElapsed: Double = 0.0
    private var autonomousDuration: Double = 3.5
    private var roamTarget: CGPoint?
    private var lastCursorPoint: CGPoint = .zero
    private var cursorIdleSeconds: Double = 0.0
    private var dangleAngularVelocity: Double = 0.0
    private var dragOffsetFromFeet: CGVector = .zero
    private var lastDragCursor: CGPoint = .zero
    private var contextualState: CatAnimationState?
    private var contextualRemaining: Double = 0.0
    private var persistentStudyMode: Bool = false
    private var pendingPounceTarget: CGPoint?
    private var behaviorCycleIndex: Int = 0

    public var catBaseSize: Double = 110.0
    public var gravity: Double = -1800.0

    public init(initialPosition: CGPoint = CGPoint(x: 420, y: 120)) {
        self.position = initialPosition
    }

    public var snapshot: CatEngineSnapshot {
        CatEngineSnapshot(
            position: position,
            velocity: velocity,
            facing: facing,
            state: state,
            lookVector: lookVector,
            dangleAngle: dangleAngle,
            phaseTime: phaseTime,
            isDragging: isDragging,
            isSleeping: state == .sleepZzz
        )
    }

    public func catHitRect(scale: Double) -> CGRect {
        let w = catBaseSize * scale
        let h = catBaseSize * scale
        return CGRect(
            x: position.x - w * 0.5,
            y: position.y,
            width: w,
            height: h
        )
    }

    public func catHeadCenter(scale: Double) -> CGPoint {
        CGPoint(x: position.x, y: position.y + catBaseSize * scale * 0.62)
    }

    public func triggerContextualAnimation(_ newState: CatAnimationState, duration: TimeInterval) {
        contextualState = newState
        contextualRemaining = max(1.0, duration)
        if !isDragging && state != .fallGravity {
            setState(newState)
        }
    }

    public func clearContextualAnimation() {
        contextualState = nil
        contextualRemaining = 0.0
        if !isDragging && state != .fallGravity {
            setState(.idleSit)
        }
    }

    public func setFocusStudyMode(_ active: Bool) {
        persistentStudyMode = active
        if active && !isDragging && contextualRemaining <= 0 {
            setState(.focusStudy)
        } else if !active && state == .focusStudy {
            setState(.idleSit)
        }
    }

    public func triggerHappyReaction() {
        guard !isDragging else { return }
        triggerContextualAnimation(.happyHop, duration: 1.4)
    }

    public func triggerPetPurr() {
        guard !isDragging else { return }
        triggerContextualAnimation(.pettedPurr, duration: 2.6)
    }

    public func beginDrag(cursor: CGPoint, scale: Double) {
        isDragging = true
        lastDragCursor = cursor
        // Hold by the scruff near top of head
        dragOffsetFromFeet = CGVector(dx: 0, dy: -catBaseSize * scale * 0.78)
        velocity = .zero
        dangleAngularVelocity = 0.0
        setState(.draggedDangle)
    }

    public func updateDrag(cursor: CGPoint, deltaTime: Double, screenBounds: CGRect, scale: Double) {
        guard isDragging else { return }
        let dt = max(0.004, min(0.05, deltaTime))
        let dx = Double(cursor.x - lastDragCursor.x)
        let horizontalSpeed = dx / dt
        lastDragCursor = cursor

        // Update position relative to scruff grip
        let targetX = Double(cursor.x) + Double(dragOffsetFromFeet.dx)
        let targetY = Double(cursor.y) + Double(dragOffsetFromFeet.dy)
        position = clampPosition(CGPoint(x: targetX, y: targetY), in: screenBounds, scale: scale)

        if abs(dx) > 1.5 {
            facing = dx > 0 ? .right : .left
        }

        // Velocity-driven damped pendulum swing
        let targetAngle = max(-0.62, min(0.62, -horizontalSpeed / 1400.0))
        let springK = 36.0
        let damping = 7.5
        let accel = (targetAngle - dangleAngle) * springK - dangleAngularVelocity * damping
        dangleAngularVelocity += accel * dt
        dangleAngle = max(-0.65, min(0.65, dangleAngle + dangleAngularVelocity * dt))
        phaseTime += dt
    }

    public func endDrag(mode: MovementMode, screenBounds: CGRect, scale: Double) {
        guard isDragging else { return }
        isDragging = false
        dangleAngle = 0.0
        dangleAngularVelocity = 0.0
        roamTarget = nil

        switch mode {
        case .dockWanderer, .followCursor:
            if position.y > screenBounds.minY + 4.0 {
                velocity = CGVector(dx: 0, dy: -40)
                setState(.fallGravity)
            } else {
                position.y = screenBounds.minY
                setState(.happyHop)
            }
        case .freeRoam:
            position = clampPosition(position, in: screenBounds, scale: scale)
            setState(.happyHop)
        case .fixedCorner:
            position = clampPosition(position, in: screenBounds, scale: scale)
            setState(.trot)
        }
    }

    public func applyPoliteDodge(offsetX: Double, screenBounds: CGRect, scale: Double) {
        guard !isDragging && state != .fallGravity else { return }
        let targetX = Double(position.x) + offsetX
        let clamped = clampPosition(CGPoint(x: targetX, y: position.y), in: screenBounds, scale: scale)
        roamTarget = clamped
        setState(.trot)
    }

    public func teleportToCorner(_ corner: ScreenCorner, in screenBounds: CGRect, scale: Double) {
        position = cornerAnchor(corner, in: screenBounds, scale: scale)
        velocity = .zero
        roamTarget = nil
        facing = (corner == .bottomRight || corner == .topRight) ? .left : .right
        setState(.peekCorner)
    }

    @discardableResult
    public func tick(
        deltaTime: Double,
        cursorPosition: CGPoint,
        screenBounds: CGRect,
        settings: AppSettings,
        timestamp: TimeInterval
    ) -> CursorInteractionOutput {
        let dt = max(0.001, min(0.08, deltaTime))
        phaseTime += dt
        stateElapsed += dt

        // Track user cursor idle duration
        if hypot(Double(cursorPosition.x - lastCursorPoint.x), Double(cursorPosition.y - lastCursorPoint.y)) > 2.0 {
            cursorIdleSeconds = 0.0
            lastCursorPoint = cursorPosition
        } else {
            cursorIdleSeconds += dt
        }

        let scale = settings.catScale
        let interaction = cursorTracker.update(
            cursor: cursorPosition,
            catHeadCenter: catHeadCenter(scale: scale),
            catHitRect: catHitRect(scale: scale),
            deltaTime: dt,
            timestamp: timestamp
        )
        lookVector = interaction.lookVector

        // 1. Active scruff drag handles its own physics
        if isDragging {
            return interaction
        }

        // 2. Gravity fall after dropping the cat
        if state == .fallGravity {
            velocity.dy += CGFloat(gravity * dt)
            position.y += velocity.dy * CGFloat(dt)
            if position.y <= screenBounds.minY {
                position.y = screenBounds.minY
                velocity = .zero
                setState(.happyHop)
            }
            position = clampPosition(position, in: screenBounds, scale: scale)
            return interaction
        }

        // 3. Petting gesture always delights the cat
        if interaction.triggeredPetting {
            triggerPetPurr()
        }

        // 4. Contextual animation override (notifications, petting, happy hop)
        if let activeContext = contextualState, contextualRemaining > 0 {
            contextualRemaining -= dt
            if state != activeContext {
                setState(activeContext)
            }
            if contextualRemaining <= 0 {
                contextualState = nil
                setState(persistentStudyMode ? .focusStudy : .idleSit)
            }
            position = clampPosition(position, in: screenBounds, scale: scale)
            return interaction
        }

        // 5. One-shot hop/buttWiggle/pounce transitions
        if state == .happyHop && stateElapsed >= state.defaultDuration {
            setState(persistentStudyMode ? .focusStudy : .idleSit)
        }

        if state == .buttWiggle {
            if stateElapsed >= state.defaultDuration {
                setState(.pounce)
            }
            return interaction
        }

        if state == .pounce {
            if let target = pendingPounceTarget {
                moveToward(target: target, speed: 460.0, dt: dt, screenBounds: screenBounds, scale: scale)
                let dist = hypot(Double(target.x - position.x), Double(target.y - position.y))
                if dist < 24.0 || stateElapsed >= state.defaultDuration {
                    pendingPounceTarget = nil
                    setState(.happyHop)
                }
            } else {
                setState(.idleSit)
            }
            return interaction
        }

        // 6. Mode-specific movement & autonomous behaviors
        if settings.laserToyMode {
            updateFollowCursor(cursor: cursorPosition, dt: dt, screenBounds: screenBounds, scale: scale, laserMode: true)
            return interaction
        }

        switch settings.movementMode {
        case .followCursor:
            updateFollowCursor(cursor: cursorPosition, dt: dt, screenBounds: screenBounds, scale: scale, laserMode: false)
        case .dockWanderer:
            updateDockWanderer(dt: dt, screenBounds: screenBounds, settings: settings, interaction: interaction)
        case .freeRoam:
            updateFreeRoam(dt: dt, screenBounds: screenBounds, settings: settings, interaction: interaction)
        case .fixedCorner:
            updateFixedCorner(dt: dt, screenBounds: screenBounds, settings: settings, interaction: interaction)
        }

        position = clampPosition(position, in: screenBounds, scale: scale)
        return interaction
    }

    // MARK: - Movement Mode Behaviors

    private func updateFollowCursor(
        cursor: CGPoint,
        dt: Double,
        screenBounds: CGRect,
        scale: Double,
        laserMode: Bool
    ) {
        let comfortOffsetX: Double = laserMode ? 18.0 : 75.0
        let sideSign: Double = cursor.x >= position.x ? -1.0 : 1.0
        let desiredTarget = clampPosition(
            CGPoint(
                x: Double(cursor.x) + sideSign * comfortOffsetX,
                y: max(Double(screenBounds.minY), Double(cursor.y) - catBaseSize * scale * 0.45)
            ),
            in: screenBounds,
            scale: scale
        )

        let dx = Double(desiredTarget.x - position.x)
        let dy = Double(desiredTarget.y - position.y)
        let dist = hypot(dx, dy)

        if dist > 340.0 || (laserMode && dist > 160.0) {
            if state != .runChase && state != .buttWiggle {
                pendingPounceTarget = desiredTarget
                facing = dx >= 0 ? .right : .left
                setState(.buttWiggle)
                return
            }
            setState(.runChase)
            moveToward(target: desiredTarget, speed: 340.0, dt: dt, screenBounds: screenBounds, scale: scale)
        } else if dist > 170.0 {
            setState(.trot)
            moveToward(target: desiredTarget, speed: 210.0, dt: dt, screenBounds: screenBounds, scale: scale)
        } else if dist > 26.0 {
            setState(.walk)
            moveToward(target: desiredTarget, speed: 120.0, dt: dt, screenBounds: screenBounds, scale: scale)
        } else {
            facing = cursor.x >= position.x ? .right : .left
            if cursorIdleSeconds > 90.0 {
                enterSleepCycle()
            } else if persistentStudyMode {
                setState(.focusStudy)
            } else if hypot(Double(cursor.x - position.x), Double(cursor.y - catHeadCenter(scale: scale).y)) <= 98.0 {
                setState(.cursorBat)
            } else {
                setState(.idleSit)
            }
        }
    }

    private func updateDockWanderer(
        dt: Double,
        screenBounds: CGRect,
        settings: AppSettings,
        interaction: CursorInteractionOutput
    ) {
        // Keep feet gently on dock floor
        if abs(position.y - screenBounds.minY) > 1.5 {
            position.y += (screenBounds.minY - position.y) * CGFloat(min(1.0, dt * 8.0))
        } else {
            position.y = screenBounds.minY
        }

        if let target = roamTarget {
            let speed: Double = (state == .zoomies) ? 310.0 : (state == .trot ? 165.0 : 95.0)
            moveToward(target: CGPoint(x: target.x, y: screenBounds.minY), speed: speed, dt: dt, screenBounds: screenBounds, scale: settings.catScale)
            if abs(Double(target.x - position.x)) < 12.0 {
                roamTarget = nil
                autonomousDuration = 3.2
                setState(persistentStudyMode ? .focusStudy : .idleSit)
            }
            return
        }

        if interaction.shouldBatAtCursor && state != .sleepZzz {
            facing = lookVector.dx >= 0 ? .right : .left
            setState(.cursorBat)
            return
        }

        if cursorIdleSeconds > 90.0 {
            enterSleepCycle()
            return
        }

        if state == .sleepZzz && cursorIdleSeconds < 2.0 {
            setState(.stretch)
            autonomousDuration = 2.0
            return
        }

        if stateElapsed >= autonomousDuration {
            pickNextDockBehavior(screenBounds: screenBounds, settings: settings)
        }
    }

    private func updateFreeRoam(
        dt: Double,
        screenBounds: CGRect,
        settings: AppSettings,
        interaction: CursorInteractionOutput
    ) {
        if let target = roamTarget {
            let speed: Double = (state == .zoomies) ? 290.0 : (state == .trot ? 155.0 : 92.0)
            moveToward(target: target, speed: speed, dt: dt, screenBounds: screenBounds, scale: settings.catScale)
            if hypot(Double(target.x - position.x), Double(target.y - position.y)) < 16.0 {
                roamTarget = nil
                autonomousDuration = 3.4
                setState(persistentStudyMode ? .focusStudy : .idleSit)
            }
            return
        }

        if interaction.shouldBatAtCursor && state != .sleepZzz {
            facing = lookVector.dx >= 0 ? .right : .left
            setState(.cursorBat)
            return
        }

        if cursorIdleSeconds > 90.0 {
            enterSleepCycle()
            return
        }

        if stateElapsed >= autonomousDuration {
            pickNextFreeRoamBehavior(screenBounds: screenBounds, settings: settings)
        }
    }

    private func updateFixedCorner(
        dt: Double,
        screenBounds: CGRect,
        settings: AppSettings,
        interaction: CursorInteractionOutput
    ) {
        let anchor = cornerAnchor(settings.fixedCorner, in: screenBounds, scale: settings.catScale)
        let dist = hypot(Double(anchor.x - position.x), Double(anchor.y - position.y))

        if dist > 12.0 {
            setState(.trot)
            moveToward(target: anchor, speed: 220.0, dt: dt, screenBounds: screenBounds, scale: settings.catScale)
            return
        }

        position = anchor
        facing = (settings.fixedCorner == .bottomRight || settings.fixedCorner == .topRight) ? .left : .right

        if interaction.shouldBatAtCursor && !settings.ghostMode && state != .sleepZzz {
            setState(.cursorBat)
            return
        }

        if cursorIdleSeconds > 90.0 {
            enterSleepCycle()
            return
        }

        if persistentStudyMode {
            setState(.focusStudy)
            return
        }

        if stateElapsed >= autonomousDuration {
            behaviorCycleIndex += 1
            switch behaviorCycleIndex % 4 {
            case 0:
                setState(.peekCorner)
                autonomousDuration = 4.0
            case 1:
                setState(.idleSit)
                autonomousDuration = 4.5
            case 2:
                setState(.grooming)
                autonomousDuration = 3.0
            default:
                setState(.stretch)
                autonomousDuration = 2.2
            }
        }
    }

    // MARK: - Helpers

    private func enterSleepCycle() {
        if state == .sleepZzz { return }
        if state == .yawnAndCurl {
            if stateElapsed >= state.defaultDuration {
                setState(.sleepZzz)
            }
        } else {
            setState(.yawnAndCurl)
        }
    }

    private func pickNextDockBehavior(screenBounds: CGRect, settings: AppSettings) {
        behaviorCycleIndex += 1
        let pad = catBaseSize * settings.catScale * 0.65
        let minX = Double(screenBounds.minX) + pad
        let maxX = max(minX + 10, Double(screenBounds.maxX) - pad)

        switch behaviorCycleIndex % 6 {
        case 0, 2:
            let nextX = deterministicStep(min: minX, max: maxX, current: Double(position.x), seed: behaviorCycleIndex)
            roamTarget = CGPoint(x: nextX, y: Double(screenBounds.minY))
            setState(.walk)
            autonomousDuration = 6.0
        case 1:
            setState(.grooming)
            autonomousDuration = 3.2
        case 3:
            setState(.stretch)
            autonomousDuration = 2.3
        case 4:
            if settings.zoomiesEnabled {
                let nextX = deterministicStep(min: minX, max: maxX, current: Double(position.x), seed: behaviorCycleIndex * 3)
                roamTarget = CGPoint(x: nextX, y: Double(screenBounds.minY))
                setState(.zoomies)
                autonomousDuration = 3.0
            } else {
                setState(.idleSit)
                autonomousDuration = 3.5
            }
        default:
            setState(persistentStudyMode ? .focusStudy : .idleSit)
            autonomousDuration = 3.5
        }
    }

    private func pickNextFreeRoamBehavior(screenBounds: CGRect, settings: AppSettings) {
        behaviorCycleIndex += 1
        let pad = catBaseSize * settings.catScale * 0.65
        let minX = Double(screenBounds.minX) + pad
        let maxX = max(minX + 10, Double(screenBounds.maxX) - pad)
        let minY = Double(screenBounds.minY)
        let maxY = max(minY + 10, Double(screenBounds.maxY) - catBaseSize * settings.catScale * 1.2)

        switch behaviorCycleIndex % 5 {
        case 0, 2:
            let nextX = deterministicStep(min: minX, max: maxX, current: Double(position.x), seed: behaviorCycleIndex * 7)
            let nextY = deterministicStep(min: minY, max: maxY, current: Double(position.y), seed: behaviorCycleIndex * 11)
            roamTarget = CGPoint(x: nextX, y: nextY)
            setState(behaviorCycleIndex % 4 == 0 ? .trot : .walk)
            autonomousDuration = 6.0
        case 1:
            setState(.grooming)
            autonomousDuration = 3.2
        case 3:
            setState(.stretch)
            autonomousDuration = 2.3
        default:
            setState(persistentStudyMode ? .focusStudy : .idleSit)
            autonomousDuration = 3.5
        }
    }

    private func deterministicStep(min minVal: Double, max maxVal: Double, current: Double, seed: Int) -> Double {
        let span = max(1.0, maxVal - minVal)
        let fraction = abs(sin(Double(seed) * 1.6180339 + current * 0.013))
        return minVal + span * fraction
    }

    private func moveToward(target: CGPoint, speed: Double, dt: Double, screenBounds: CGRect, scale: Double) {
        let dx = Double(target.x - position.x)
        let dy = Double(target.y - position.y)
        let dist = hypot(dx, dy)
        guard dist > 0.5 else { return }

        let step = min(dist, speed * dt)
        let vx = (dx / dist) * (step / dt)
        let vy = (dy / dist) * (step / dt)
        velocity = CGVector(dx: vx, dy: vy)
        position.x += CGFloat((dx / dist) * step)
        position.y += CGFloat((dy / dist) * step)
        if abs(dx) > 1.0 {
            facing = dx > 0 ? .right : .left
        }
        position = clampPosition(position, in: screenBounds, scale: scale)
    }

    public func cornerAnchor(_ corner: ScreenCorner, in bounds: CGRect, scale: Double) -> CGPoint {
        let halfW = catBaseSize * scale * 0.58
        let fullH = catBaseSize * scale * 1.08
        switch corner {
        case .bottomRight:
            return CGPoint(x: bounds.maxX - halfW - 18, y: bounds.minY + 4)
        case .bottomLeft:
            return CGPoint(x: bounds.minX + halfW + 18, y: bounds.minY + 4)
        case .topRight:
            return CGPoint(x: bounds.maxX - halfW - 18, y: bounds.maxY - fullH - 18)
        case .topLeft:
            return CGPoint(x: bounds.minX + halfW + 18, y: bounds.maxY - fullH - 18)
        }
    }

    public func clampPosition(_ point: CGPoint, in bounds: CGRect, scale: Double) -> CGPoint {
        let halfW = CGFloat(catBaseSize * scale * 0.5)
        let topH = CGFloat(catBaseSize * scale)
        let minX = bounds.minX + halfW
        let maxX = max(minX, bounds.maxX - halfW)
        let minY = bounds.minY
        let maxY = max(minY, bounds.maxY - topH)
        return CGPoint(
            x: min(max(point.x, minX), maxX),
            y: min(max(point.y, minY), maxY)
        )
    }

    private func setState(_ newState: CatAnimationState) {
        if state != newState {
            state = newState
            stateElapsed = 0.0
        }
    }
}
