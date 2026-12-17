import SwiftUI
import MeowSpriteCore

public struct CatCharacterCanvasView: View {
    public let colorTheme: CatColorTheme
    public let accessories: CatAccessoryConfig
    public let state: CatAnimationState
    public let facing: CatFacingDirection
    public let lookVector: CGVector
    public let dangleAngle: Double
    public let phaseTime: Double
    public let scale: Double
    public let particles: CatParticleSystem?
    public let pomodoroBadge: String?

    public init(
        colorTheme: CatColorTheme,
        accessories: CatAccessoryConfig,
        state: CatAnimationState,
        facing: CatFacingDirection,
        lookVector: CGVector,
        dangleAngle: Double,
        phaseTime: Double,
        scale: Double = 1.0,
        particles: CatParticleSystem? = nil,
        pomodoroBadge: String? = nil
    ) {
        self.colorTheme = colorTheme
        self.accessories = accessories
        self.state = state
        self.facing = facing
        self.lookVector = lookVector
        self.dangleAngle = dangleAngle
        self.phaseTime = phaseTime
        self.scale = scale
        self.particles = particles
        self.pomodoroBadge = pomodoroBadge
    }

    public var body: some View {
        let baseCanvas = Canvas { context, size in
            let palette = colorTheme.palette
            let centerX = size.width * 0.5
            let footY = size.height - 16.0

            // Draw contact ground shadow (shrinks when jumping or dangling)
            drawGroundShadow(in: &context, centerX: centerX, footY: footY)

            // Draw cat rig centered at (centerX, footY)
            context.drawLayer { layer in
                layer.translateBy(x: centerX, y: footY)
                layer.scaleBy(x: scale, y: scale)

                // Jump / bounce vertical offset
                let jumpY = verticalBounceOffset()
                layer.translateBy(x: 0, y: jumpY)

                // Dangle pendulum rotation anchored at scruff (top of neck)
                if state == .draggedDangle {
                    layer.translateBy(x: 0, y: -74)
                    layer.rotate(by: Angle(radians: dangleAngle))
                    layer.translateBy(x: 0, y: 74)
                }

                // Horizontal facing flip (base art faces right)
                let flipX: CGFloat = (facing == .left) ? -1.0 : 1.0
                let localLook = CGVector(dx: lookVector.dx * flipX, dy: lookVector.dy)
                layer.scaleBy(x: flipX, y: 1.0)

                if state == .sleepZzz {
                    drawSleepingLoaf(in: &layer, palette: palette)
                } else {
                    drawTail(in: &layer, palette: palette)
                    drawBodyAndPaws(in: &layer, palette: palette)
                    drawCollar(in: &layer)
                    drawHead(in: &layer, palette: palette, localLook: localLook)
                    drawHeadwear(in: &layer)
                    drawContextualProps(in: &layer, palette: palette)
                }
            }

            // Draw floating particles in unflipped overlay space
            particles?.draw(in: &context)

            // Optional Pomodoro countdown badge pill near paws
            if let badge = pomodoroBadge, !badge.isEmpty {
                let pillRect = CGRect(x: centerX - 30, y: footY - 12, width: 60, height: 18)
                let pillPath = Path(roundedRect: pillRect, cornerRadius: 9)
                context.fill(pillPath, with: .color(Color.black.opacity(0.72)))
                let txt = Text("⏱ \(badge)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                context.draw(txt, at: CGPoint(x: centerX, y: footY - 3))
            }
        }

        if accessories.pixelArtMode {
            // Crisp retro pixel-art look by downsampling & nearest-neighbor crisp rendering
            baseCanvas
                .drawingGroup(opaque: false, colorMode: .nonLinear)
                .scaleEffect(0.36)
                .scaleEffect(1.0 / 0.36)
        } else {
            baseCanvas
        }
    }

    // MARK: - Ground Shadow & Bounce

    private func verticalBounceOffset() -> Double {
        switch state {
        case .walk:
            return -abs(sin(phaseTime * 7.5)) * 4.0
        case .trot:
            return -abs(sin(phaseTime * 11.0)) * 7.0
        case .runChase, .zoomies:
            return -abs(sin(phaseTime * 15.0)) * 11.0
        case .pounce:
            return -abs(sin(phaseTime * 8.0)) * 22.0
        case .happyHop, .celebrateConfetti, .guestWave:
            return -abs(sin(phaseTime * 9.5)) * 14.0
        case .draggedDangle:
            return -10.0
        case .pettedPurr:
            return sin(phaseTime * 28.0) * 0.8
        default:
            return 0.0
        }
    }

    private func drawGroundShadow(in context: inout GraphicsContext, centerX: CGFloat, footY: CGFloat) {
        let lift = max(0.0, -verticalBounceOffset())
        let shadowScale = max(0.45, 1.0 - lift / 55.0) * scale
        let alpha = state == .draggedDangle ? 0.08 : (0.18 * max(0.4, 1.0 - lift / 45.0))
        let w = 62.0 * shadowScale
        let h = 13.0 * shadowScale
        let rect = CGRect(x: centerX - w * 0.5, y: footY - h * 0.45, width: w, height: h)
        context.fill(Path(ellipseIn: rect), with: .color(Color.black.opacity(alpha)))
    }

    // MARK: - Tail

    private func drawTail(in context: inout GraphicsContext, palette: CatCoatPalette) {
        let freq: Double = {
            switch state {
            case .runChase, .zoomies, .buttWiggle, .pounce: return 11.0
            case .pettedPurr, .happyHop, .celebrateConfetti: return 7.5
            case .batteryLowTired: return 1.5
            default: return 3.2
            }
        }()
        let amp: Double = (state == .buttWiggle) ? 14.0 : 8.5
        let wag = sin(phaseTime * freq) * amp

        var tail = Path()
        let start = CGPoint(x: -19, y: -20)
        let ctrl1 = CGPoint(x: -44, y: -24 + wag * 0.4)
        let ctrl2 = CGPoint(x: -46 + wag * 0.5, y: -54)
        let tip = CGPoint(x: -32 + wag, y: -62 + abs(wag) * 0.25)

        tail.move(to: start)
        tail.addCurve(to: tip, control1: ctrl1, control2: ctrl2)

        context.stroke(
            tail,
            with: .color(palette.outline.swiftUIColor),
            style: StrokeStyle(lineWidth: 13.5, lineCap: .round)
        )
        context.stroke(
            tail,
            with: .color(palette.coatPrimary.swiftUIColor),
            style: StrokeStyle(lineWidth: 9.2, lineCap: .round)
        )

        if palette.hasTabbyStripes {
            context.stroke(
                tail,
                with: .color(palette.coatStripe.swiftUIColor),
                style: StrokeStyle(lineWidth: 8.5, lineCap: .butt, dash: [4.5, 6.5])
            )
        }
    }

    // MARK: - Body & 4 Paws

    private func drawBodyAndPaws(in context: inout GraphicsContext, palette: CatCoatPalette) {
        let breath = sin(phaseTime * 3.0) * 0.03
        var scaleX = 1.0 + breath
        var scaleY = 1.0 - breath

        if state == .stretch || state == .stretchExercise {
            scaleX = 1.18
            scaleY = 0.86
        } else if state == .buttWiggle {
            let wiggle = sin(phaseTime * 22.0) * 0.09
            scaleX = 1.08 + wiggle
            scaleY = 0.90 - wiggle * 0.5
        } else if state == .draggedDangle {
            scaleX = 0.86
            scaleY = 1.24
        }

        context.drawLayer { bodyCtx in
            bodyCtx.scaleBy(x: scaleX, y: scaleY)

            // Back legs (drawn behind body)
            let stridePhase = strideCycleOffset()
            drawPaw(
                in: &bodyCtx,
                x: -14 + stridePhase.backLeftX,
                y: -8 + stridePhase.backLeftY,
                palette: palette,
                showToeBeans: state == .draggedDangle || state == .happyHop
            )
            drawPaw(
                in: &bodyCtx,
                x: 8 + stridePhase.backRightX,
                y: -8 + stridePhase.backRightY,
                palette: palette,
                showToeBeans: state == .draggedDangle
            )

            // Chubby pear/bean body
            let bodyRect = CGRect(x: -24, y: -48, width: 48, height: 42)
            let bodyPath = Path(roundedRect: bodyRect, cornerRadius: 21)
            bodyCtx.fill(bodyPath, with: .color(palette.coatPrimary.swiftUIColor))

            // Soft belly shade at bottom
            let shadeRect = CGRect(x: -21, y: -22, width: 42, height: 15)
            bodyCtx.fill(Path(ellipseIn: shadeRect), with: .color(palette.coatSecondary.swiftUIColor.opacity(0.65)))

            // Creamy chest bib
            let chestRect = CGRect(x: -6, y: -44, width: 22, height: 24)
            bodyCtx.fill(Path(ellipseIn: chestRect), with: .color(palette.bellyAndPaws.swiftUIColor))

            // Back tabby stripes for Orange & Light Gray
            if palette.hasTabbyStripes {
                for i in 0..<2 {
                    let yOff = -36.0 + Double(i) * 9.0
                    var stripe = Path()
                    stripe.move(to: CGPoint(x: -22, y: yOff))
                    stripe.addQuadCurve(to: CGPoint(x: -10, y: yOff + 2), control: CGPoint(x: -16, y: yOff - 2))
                    bodyCtx.stroke(stripe, with: .color(palette.coatStripe.swiftUIColor), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                }
            }

            // Crisp hand-drawn outline
            bodyCtx.stroke(bodyPath, with: .color(palette.outline.swiftUIColor), lineWidth: 2.6)

            // Front paws (special animations for cursorBat, grooming, guestWave)
            if state == .cursorBat || state == .guestWave {
                let waveY = sin(phaseTime * 14.0) * 6.0
                drawPaw(in: &bodyCtx, x: -7, y: -6, palette: palette, showToeBeans: false)
                drawPaw(in: &bodyCtx, x: 22, y: -32 + waveY, palette: palette, showToeBeans: true)
            } else if state == .grooming {
                let lickY = sin(phaseTime * 9.0) * 5.0
                drawPaw(in: &bodyCtx, x: -7, y: -6, palette: palette, showToeBeans: false)
                drawPaw(in: &bodyCtx, x: 16, y: -42 + lickY, palette: palette, showToeBeans: true)
            } else {
                drawPaw(
                    in: &bodyCtx,
                    x: -6 + stridePhase.frontLeftX,
                    y: -6 + stridePhase.frontLeftY,
                    palette: palette,
                    showToeBeans: state == .draggedDangle
                )
                drawPaw(
                    in: &bodyCtx,
                    x: 13 + stridePhase.frontRightX,
                    y: -6 + stridePhase.frontRightY,
                    palette: palette,
                    showToeBeans: state == .draggedDangle
                )
            }
        }
    }

    private struct StrideOffsets {
        var frontLeftX: Double = 0, frontLeftY: Double = 0
        var frontRightX: Double = 0, frontRightY: Double = 0
        var backLeftX: Double = 0, backLeftY: Double = 0
        var backRightX: Double = 0, backRightY: Double = 0
    }

    private func strideCycleOffset() -> StrideOffsets {
        var o = StrideOffsets()
        switch state {
        case .walk, .trot, .runChase, .zoomies:
            let speed: Double = (state == .walk) ? 8.0 : (state == .trot ? 12.0 : 16.0)
            let amp: Double = (state == .walk) ? 4.5 : 7.5
            let s = sin(phaseTime * speed)
            let c = cos(phaseTime * speed)
            o.frontLeftX = s * amp
            o.frontLeftY = -max(0, c) * 4.5
            o.frontRightX = -s * amp
            o.frontRightY = -max(0, -c) * 4.5
            o.backLeftX = -s * amp
            o.backLeftY = -max(0, -c) * 4.0
            o.backRightX = s * amp
            o.backRightY = -max(0, c) * 4.0
        case .draggedDangle:
            let kick = sin(phaseTime * 11.0) * 4.0
            o.backLeftY = 8.0 + kick
            o.backRightY = 8.0 - kick
            o.frontLeftY = 5.0 - kick * 0.5
            o.frontRightY = 5.0 + kick * 0.5
        default:
            break
        }
        return o
    }

    private func drawPaw(
        in context: inout GraphicsContext,
        x: Double,
        y: Double,
        palette: CatCoatPalette,
        showToeBeans: Bool
    ) {
        let rect = CGRect(x: x - 6.5, y: y - 5.5, width: 13.0, height: 11.0)
        let pawPath = Path(ellipseIn: rect)
        context.fill(pawPath, with: .color(palette.bellyAndPaws.swiftUIColor))
        context.stroke(pawPath, with: .color(palette.outline.swiftUIColor), lineWidth: 2.2)

        if showToeBeans {
            let beanColor = palette.innerEarAndNose.swiftUIColor
            context.fill(Path(ellipseIn: CGRect(x: x - 2.2, y: y - 1.2, width: 4.4, height: 3.4)), with: .color(beanColor))
            context.fill(Path(ellipseIn: CGRect(x: x - 3.6, y: y - 3.6, width: 2.1, height: 2.1)), with: .color(beanColor))
            context.fill(Path(ellipseIn: CGRect(x: x - 1.0, y: y - 4.2, width: 2.1, height: 2.1)), with: .color(beanColor))
            context.fill(Path(ellipseIn: CGRect(x: x + 1.5, y: y - 3.6, width: 2.1, height: 2.1)), with: .color(beanColor))
        }
    }

    // MARK: - Head, Ears, Cursor-Tracking Eyes, Nose & Whiskers

    private func drawHead(in context: inout GraphicsContext, palette: CatCoatPalette, localLook: CGVector) {
        let headCenter = CGPoint(x: 4, y: -62)
        let headTilt = localLook.dx * 0.08 + sin(phaseTime * 2.2) * 0.02

        context.drawLayer { headCtx in
            headCtx.translateBy(x: headCenter.x, y: headCenter.y)
            headCtx.rotate(by: Angle(radians: headTilt))

            // Ear twitch & droop
            let twitch = (Int(phaseTime * 2.0) % 7 == 0) ? sin(phaseTime * 28.0) * 0.14 : 0.0
            let earDroop: Double = (state == .batteryLowTired || state == .weatherStormy) ? 0.35 : 0.0

            // Left ear
            drawEar(in: &headCtx, origin: CGPoint(x: -16, y: -15), tilt: -0.22 - earDroop + twitch, palette: palette)
            // Right ear
            drawEar(in: &headCtx, origin: CGPoint(x: 16, y: -15), tilt: 0.22 + earDroop, palette: palette)

            // Big kawaii chubby head oval
            let headRect = CGRect(x: -28, y: -23, width: 56, height: 46)
            let headPath = Path(ellipseIn: headRect)
            headCtx.fill(headPath, with: .color(palette.coatPrimary.swiftUIColor))

            // Soft bottom cheek shading
            let chinShade = CGRect(x: -23, y: 5, width: 46, height: 15)
            headCtx.fill(Path(ellipseIn: chinShade), with: .color(palette.coatSecondary.swiftUIColor.opacity(0.45)))

            // Creamy muzzle patch on Orange / LightGray
            if colorTheme != .white {
                let muzzleRect = CGRect(x: -13, y: 2, width: 26, height: 16)
                headCtx.fill(Path(ellipseIn: muzzleRect), with: .color(palette.bellyAndPaws.swiftUIColor))
            }

            // Tabby forehead "M" stripes + cheek stripes
            if palette.hasTabbyStripes {
                let stripeColor = palette.coatStripe.swiftUIColor
                for offset in [-6.5, 0.0, 6.5] {
                    var s = Path()
                    s.move(to: CGPoint(x: offset, y: -21))
                    s.addLine(to: CGPoint(x: offset * 0.72, y: -11))
                    headCtx.stroke(s, with: .color(stripeColor), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                }
                for side in [-1.0, 1.0] {
                    for row in [-1.0, 4.0] {
                        var cs = Path()
                        cs.move(to: CGPoint(x: side * 25, y: row))
                        cs.addLine(to: CGPoint(x: side * 19, y: row + 1.5))
                        headCtx.stroke(cs, with: .color(stripeColor), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                    }
                }
            }

            // Head outline
            headCtx.stroke(headPath, with: .color(palette.outline.swiftUIColor), lineWidth: 2.6)

            // Rosy blush cheeks
            headCtx.fill(Path(ellipseIn: CGRect(x: -22, y: 4, width: 10, height: 5.5)), with: .color(palette.cheekBlush.swiftUIColor))
            headCtx.fill(Path(ellipseIn: CGRect(x: 12, y: 4, width: 10, height: 5.5)), with: .color(palette.cheekBlush.swiftUIColor))

            // Eyes (remember: +localLook.dy = cursor ABOVE cat -> negative Canvas Y!)
            drawEyes(in: &headCtx, palette: palette, localLook: localLook)

            // Cute pink nose
            var nose = Path()
            nose.move(to: CGPoint(x: -3.2, y: 4.5))
            nose.addLine(to: CGPoint(x: 3.2, y: 4.5))
            nose.addLine(to: CGPoint(x: 0.0, y: 8.2))
            nose.closeSubpath()
            headCtx.fill(nose, with: .color(palette.innerEarAndNose.swiftUIColor))

            // Expressive mouth ('ω' or open yawn / meow)
            drawMouth(in: &headCtx, palette: palette)

            // Delicate whiskers
            drawWhiskers(in: &headCtx, outline: palette.outline.swiftUIColor)
        }
    }

    private func drawEar(in context: inout GraphicsContext, origin: CGPoint, tilt: Double, palette: CatCoatPalette) {
        context.drawLayer { earCtx in
            earCtx.translateBy(x: origin.x, y: origin.y)
            earCtx.rotate(by: Angle(radians: tilt))

            var outer = Path()
            outer.move(to: CGPoint(x: -10, y: 4))
            outer.addQuadCurve(to: CGPoint(x: 0, y: -18), control: CGPoint(x: -8, y: -12))
            outer.addQuadCurve(to: CGPoint(x: 10, y: 4), control: CGPoint(x: 8, y: -12))
            outer.closeSubpath()
            earCtx.fill(outer, with: .color(palette.coatPrimary.swiftUIColor))
            earCtx.stroke(outer, with: .color(palette.outline.swiftUIColor), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))

            var inner = Path()
            inner.move(to: CGPoint(x: -5.5, y: 2))
            inner.addQuadCurve(to: CGPoint(x: 0, y: -11), control: CGPoint(x: -4, y: -7))
            inner.addQuadCurve(to: CGPoint(x: 5.5, y: 2), control: CGPoint(x: 4, y: -7))
            inner.closeSubpath()
            earCtx.fill(inner, with: .color(palette.innerEarAndNose.swiftUIColor))
        }
    }

    private func drawEyes(in context: inout GraphicsContext, palette: CatCoatPalette, localLook: CGVector) {
        let eyePositions = [CGPoint(x: -11.0, y: -1.5), CGPoint(x: 11.0, y: -1.5)]
        let outline = palette.outline.swiftUIColor

        // Periodic natural blink (~every 4.2 seconds for 0.14s)
        let blinkCycle = phaseTime.truncatingRemainder(dividingBy: 4.2)
        let isBlinking = blinkCycle > 4.06 && state != .draggedDangle && state != .pounce

        if state == .pettedPurr || state == .happyHop || state == .celebrateConfetti || state == .guestWave {
            // Happy '^  ^' arcs
            for pos in eyePositions {
                var arc = Path()
                arc.move(to: CGPoint(x: pos.x - 5.2, y: pos.y + 1.5))
                arc.addQuadCurve(to: CGPoint(x: pos.x + 5.2, y: pos.y + 1.5), control: CGPoint(x: pos.x, y: pos.y - 6.0))
                context.stroke(arc, with: .color(outline), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            }
            return
        }

        if state == .yawnAndCurl || state == .batteryLowTired || isBlinking {
            // Cozy closed '∪  ∪' arcs
            for pos in eyePositions {
                var arc = Path()
                arc.move(to: CGPoint(x: pos.x - 5.0, y: pos.y))
                arc.addQuadCurve(to: CGPoint(x: pos.x + 5.0, y: pos.y), control: CGPoint(x: pos.x, y: pos.y + 4.5))
                context.stroke(arc, with: .color(outline), style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
            }
            return
        }

        // Open expressive cursor-tracking eyes!
        let maxShiftX = 2.6
        let maxShiftY = 2.2
        // Flip dy for Canvas (+localLook.dy = cursor ABOVE -> negative Canvas Y!)
        let pupilOffsetX = Double(localLook.dx) * maxShiftX
        let pupilOffsetY = -Double(localLook.dy) * maxShiftY

        let isWide = (state == .draggedDangle || state == .buttWiggle || state == .pounce || state == .runChase)
        let eyeW: Double = isWide ? 11.2 : 10.0
        let eyeH: Double = isWide ? 12.2 : 11.0

        for pos in eyePositions {
            // White sclera base
            let scleraRect = CGRect(x: pos.x - eyeW * 0.5, y: pos.y - eyeH * 0.5, width: eyeW, height: eyeH)
            context.fill(Path(ellipseIn: scleraRect), with: .color(.white))

            // Colored iris shifted toward cursor
            let irisW = eyeW * 0.80
            let irisH = eyeH * 0.82
            let irisRect = CGRect(
                x: pos.x - irisW * 0.5 + pupilOffsetX * 0.7,
                y: pos.y - irisH * 0.5 + pupilOffsetY * 0.7,
                width: irisW,
                height: irisH
            )
            context.fill(Path(ellipseIn: irisRect), with: .color(palette.eyeIris.swiftUIColor))

            // Dark glossy pupil (dilates when hunting/surprised!)
            let pupilScale = isWide ? 0.62 : 0.50
            let pW = eyeW * pupilScale
            let pH = eyeH * pupilScale
            let pupilRect = CGRect(
                x: pos.x - pW * 0.5 + pupilOffsetX,
                y: pos.y - pH * 0.5 + pupilOffsetY,
                width: pW,
                height: pH
            )
            context.fill(Path(ellipseIn: pupilRect), with: .color(Color(red: 0.12, green: 0.12, blue: 0.16)))

            // Dual kawaii catchlight sparkles
            context.fill(
                Path(ellipseIn: CGRect(x: pos.x - 2.8 + pupilOffsetX * 0.4, y: pos.y - 3.6 + pupilOffsetY * 0.4, width: 3.1, height: 3.1)),
                with: .color(.white)
            )
            context.fill(
                Path(ellipseIn: CGRect(x: pos.x + 1.2 + pupilOffsetX * 0.4, y: pos.y + 1.4 + pupilOffsetY * 0.4, width: 1.6, height: 1.6)),
                with: .color(.white.opacity(0.9))
            )

            // Crisp eye outline
            context.stroke(Path(ellipseIn: scleraRect), with: .color(outline), lineWidth: 1.7)
        }
    }

    private func drawMouth(in context: inout GraphicsContext, palette: CatCoatPalette) {
        let outline = palette.outline.swiftUIColor
        if state == .yawnAndCurl || state == .draggedDangle {
            let openRect = CGRect(x: -3.5, y: 8.5, width: 7.0, height: state == .yawnAndCurl ? 7.5 : 5.5)
            context.fill(Path(ellipseIn: openRect), with: .color(palette.innerEarAndNose.swiftUIColor))
            context.stroke(Path(ellipseIn: openRect), with: .color(outline), lineWidth: 1.6)
            return
        }

        // Classic cute cat 'ω' smile
        var mouth = Path()
        mouth.move(to: CGPoint(x: -6.2, y: 10.0))
        mouth.addQuadCurve(to: CGPoint(x: 0.0, y: 8.6), control: CGPoint(x: -3.0, y: 13.5))
        mouth.addQuadCurve(to: CGPoint(x: 6.2, y: 10.0), control: CGPoint(x: 3.0, y: 13.5))
        context.stroke(mouth, with: .color(outline), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
    }

    private func drawWhiskers(in context: inout GraphicsContext, outline: Color) {
        let whiskerColor = outline.opacity(0.6)
        for side in [-1.0, 1.0] {
            for idx in 0..<3 {
                let yBase = 4.0 + Double(idx) * 3.4
                let dy = Double(idx - 1) * 1.8
                var w = Path()
                w.move(to: CGPoint(x: side * 21, y: yBase))
                w.addLine(to: CGPoint(x: side * 34, y: yBase + dy))
                context.stroke(w, with: .color(whiskerColor), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            }
        }
    }

    // MARK: - Sleeping Loaf Mode

    private func drawSleepingLoaf(in context: inout GraphicsContext, palette: CatCoatPalette) {
        let breath = sin(phaseTime * 1.8) * 0.035
        context.drawLayer { loaf in
            loaf.scaleBy(x: 1.0 + breath, y: 1.0 - breath)

            // Curled loaf body
            let loafRect = CGRect(x: -34, y: -38, width: 68, height: 36)
            let loafPath = Path(roundedRect: loafRect, cornerRadius: 18)
            loaf.fill(loafPath, with: .color(palette.coatPrimary.swiftUIColor))
            loaf.stroke(loafPath, with: .color(palette.outline.swiftUIColor), lineWidth: 2.6)

            // Curled tail hugging front
            var tail = Path()
            tail.move(to: CGPoint(x: -28, y: -12))
            tail.addQuadCurve(to: CGPoint(x: 16, y: -5), control: CGPoint(x: -6, y: 2))
            loaf.stroke(tail, with: .color(palette.outline.swiftUIColor), style: StrokeStyle(lineWidth: 11, lineCap: .round))
            loaf.stroke(tail, with: .color(palette.coatSecondary.swiftUIColor), style: StrokeStyle(lineWidth: 7, lineCap: .round))

            // Resting head on paws
            let headRect = CGRect(x: 4, y: -42, width: 34, height: 30)
            let headPath = Path(ellipseIn: headRect)
            loaf.fill(headPath, with: .color(palette.coatPrimary.swiftUIColor))
            loaf.stroke(headPath, with: .color(palette.outline.swiftUIColor), lineWidth: 2.5)

            // Tiny tucked ears
            drawEar(in: &loaf, origin: CGPoint(x: 12, y: -39), tilt: -0.25, palette: palette)
            drawEar(in: &loaf, origin: CGPoint(x: 30, y: -39), tilt: 0.25, palette: palette)

            // Peaceful closed eyes
            for ex in [15.0, 27.0] {
                var eye = Path()
                eye.move(to: CGPoint(x: ex - 3.5, y: -27))
                eye.addQuadCurve(to: CGPoint(x: ex + 3.5, y: -27), control: CGPoint(x: ex, y: -23.5))
                loaf.stroke(eye, with: .color(palette.outline.swiftUIColor), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
            }

            // Tiny cozy nightcap
            var cap = Path()
            cap.move(to: CGPoint(x: 10, y: -40))
            cap.addQuadCurve(to: CGPoint(x: 34, y: -40), control: CGPoint(x: 20, y: -62))
            cap.closeSubpath()
            loaf.fill(cap, with: .color(Color(red: 0.42, green: 0.52, blue: 0.88)))
            loaf.fill(Path(ellipseIn: CGRect(x: 17, y: -56, width: 7, height: 7)), with: .color(.white))
        }
    }

    // MARK: - Accessories & Contextual Notification Props

    private func drawCollar(in context: inout GraphicsContext) {
        guard accessories.collarStyle != .none else { return }
        var band = Path()
        band.move(to: CGPoint(x: -14, y: -42))
        band.addQuadCurve(to: CGPoint(x: 20, y: -42), control: CGPoint(x: 3, y: -36))

        switch accessories.collarStyle {
        case .none:
            break
        case .redCollarBell:
            context.stroke(band, with: .color(Color(red: 0.92, green: 0.25, blue: 0.28)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            let bell = CGRect(x: 0.5, y: -40, width: 8.5, height: 8.5)
            context.fill(Path(ellipseIn: bell), with: .color(Color(red: 1.0, green: 0.82, blue: 0.22)))
            context.stroke(Path(ellipseIn: bell), with: .color(Color(red: 0.55, green: 0.36, blue: 0.05)), lineWidth: 1.3)
        case .blueRibbon:
            context.stroke(band, with: .color(Color(red: 0.22, green: 0.56, blue: 0.96)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        case .pinkBowTie:
            context.stroke(band, with: .color(Color(red: 1.0, green: 0.48, blue: 0.68)), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
            var bow = Path()
            bow.move(to: CGPoint(x: 4, y: -37))
            bow.addLine(to: CGPoint(x: -4, y: -42))
            bow.addLine(to: CGPoint(x: -4, y: -32))
            bow.closeSubpath()
            bow.move(to: CGPoint(x: 4, y: -37))
            bow.addLine(to: CGPoint(x: 12, y: -42))
            bow.addLine(to: CGPoint(x: 12, y: -32))
            bow.closeSubpath()
            context.fill(bow, with: .color(Color(red: 1.0, green: 0.38, blue: 0.62)))
        case .greenBandana:
            var bandana = Path()
            bandana.move(to: CGPoint(x: -10, y: -41))
            bandana.addLine(to: CGPoint(x: 18, y: -41))
            bandana.addLine(to: CGPoint(x: 4, y: -27))
            bandana.closeSubpath()
            context.fill(bandana, with: .color(Color(red: 0.22, green: 0.72, blue: 0.48)))
        }
    }

    private func drawHeadwear(in context: inout GraphicsContext) {
        switch accessories.headwear {
        case .none:
            break
        case .roundGlasses:
            drawRoundGlasses(in: &context, tint: Color(red: 0.22, green: 0.25, blue: 0.32), tintedLenses: false)
        case .partyHat:
            var cone = Path()
            cone.move(to: CGPoint(x: -6, y: -82))
            cone.addLine(to: CGPoint(x: 4, y: -106))
            cone.addLine(to: CGPoint(x: 14, y: -82))
            cone.closeSubpath()
            context.fill(cone, with: .color(Color(red: 1.0, green: 0.42, blue: 0.58)))
            context.fill(Path(ellipseIn: CGRect(x: 0.5, y: -110, width: 7, height: 7)), with: .color(.yellow))
        case .cozyBeanie:
            let beanie = Path(roundedRect: CGRect(x: -14, y: -92, width: 36, height: 15), cornerRadius: 7)
            context.fill(beanie, with: .color(Color(red: 0.88, green: 0.32, blue: 0.36)))
            context.fill(Path(ellipseIn: CGRect(x: 0, y: -99, width: 9, height: 9)), with: .color(.white))
        case .flowerCrown:
            for (i, fx) in [-10.0, 4.0, 18.0].enumerated() {
                let c: Color = [Color.pink, Color.yellow, Color.mint][i]
                context.fill(Path(ellipseIn: CGRect(x: fx - 4.5, y: -87, width: 9, height: 9)), with: .color(c))
                context.fill(Path(ellipseIn: CGRect(x: fx - 1.5, y: -84, width: 3, height: 3)), with: .color(.white))
            }
        }
    }

    private func drawRoundGlasses(in context: inout GraphicsContext, tint: Color, tintedLenses: Bool) {
        let left = CGRect(x: -14, y: -70, width: 15, height: 14)
        let right = CGRect(x: 7, y: -70, width: 15, height: 14)
        if tintedLenses {
            context.fill(Path(ellipseIn: left), with: .color(Color.black.opacity(0.75)))
            context.fill(Path(ellipseIn: right), with: .color(Color.black.opacity(0.75)))
        }
        context.stroke(Path(ellipseIn: left), with: .color(tint), lineWidth: 2.0)
        context.stroke(Path(ellipseIn: right), with: .color(tint), lineWidth: 2.0)
        var bridge = Path()
        bridge.move(to: CGPoint(x: 1, y: -63))
        bridge.addLine(to: CGPoint(x: 7, y: -63))
        context.stroke(bridge, with: .color(tint), lineWidth: 2.0)
    }

    private func drawContextualProps(in context: inout GraphicsContext, palette: CatCoatPalette) {
        guard let prop = state.contextualProp else { return }
        switch prop {
        case .waterCup:
            let cup = Path(roundedRect: CGRect(x: 20, y: -36, width: 14, height: 18), cornerRadius: 3)
            context.fill(cup, with: .color(Color(red: 0.45, green: 0.80, blue: 1.0)))
            context.stroke(cup, with: .color(palette.outline.swiftUIColor), lineWidth: 1.6)
            var straw = Path()
            straw.move(to: CGPoint(x: 27, y: -36))
            straw.addLine(to: CGPoint(x: 31, y: -46))
            context.stroke(straw, with: .color(.pink), lineWidth: 2.2)
        case .sweatband:
            let band = Path(roundedRect: CGRect(x: -18, y: -81, width: 44, height: 7), cornerRadius: 3.5)
            context.fill(band, with: .color(Color(red: 0.25, green: 0.78, blue: 0.56)))
        case .studyGlasses:
            drawRoundGlasses(in: &context, tint: Color(red: 0.18, green: 0.32, blue: 0.62), tintedLenses: false)
        case .sunglasses:
            drawRoundGlasses(in: &context, tint: Color(red: 0.15, green: 0.15, blue: 0.18), tintedLenses: true)
        case .umbrella:
            var pole = Path()
            pole.move(to: CGPoint(x: 18, y: -30))
            pole.addLine(to: CGPoint(x: 18, y: -98))
            context.stroke(pole, with: .color(Color(red: 0.45, green: 0.28, blue: 0.12)), lineWidth: 2.5)
            var canopy = Path()
            canopy.move(to: CGPoint(x: -18, y: -90))
            canopy.addQuadCurve(to: CGPoint(x: 52, y: -90), control: CGPoint(x: 17, y: -124))
            canopy.closeSubpath()
            context.fill(canopy, with: .color(Color(red: 1.0, green: 0.82, blue: 0.22)))
            context.stroke(canopy, with: .color(palette.outline.swiftUIColor), lineWidth: 2.0)
        case .scarf:
            let scarf = Path(roundedRect: CGRect(x: -16, y: -45, width: 40, height: 9), cornerRadius: 4)
            context.fill(scarf, with: .color(Color(red: 0.86, green: 0.22, blue: 0.28)))
            let tail = Path(roundedRect: CGRect(x: 12, y: -39, width: 8, height: 18), cornerRadius: 3)
            context.fill(tail, with: .color(Color(red: 0.86, green: 0.22, blue: 0.28)))
        case .cardboardBox:
            let box = Path(roundedRect: CGRect(x: -30, y: -44, width: 62, height: 42), cornerRadius: 4)
            context.fill(box, with: .color(Color(red: 0.78, green: 0.58, blue: 0.36)))
            context.stroke(box, with: .color(Color(red: 0.48, green: 0.33, blue: 0.18)), lineWidth: 2.2)
        case .lowBatteryPlug:
            let icon = Text("🪫").font(.system(size: 18))
            context.draw(icon, at: CGPoint(x: 32, y: -74))
        case .lightningAura:
            let bolt = Text("⚡").font(.system(size: 18))
            context.draw(bolt, at: CGPoint(x: 32, y: -74 + sin(phaseTime * 8) * 3))
        case .handFan:
            let wag = sin(phaseTime * 18.0) * 0.35
            context.drawLayer { fanCtx in
                fanCtx.translateBy(x: 28, y: -44)
                fanCtx.rotate(by: Angle(radians: wag))
                var fan = Path()
                fan.move(to: .zero)
                fan.addArc(center: .zero, radius: 16, startAngle: .degrees(-130), endAngle: .degrees(-40), clockwise: false)
                fan.closeSubpath()
                fanCtx.fill(fan, with: .color(Color(red: 1.0, green: 0.45, blue: 0.45)))
            }
            // Cute sweat drop
            let drop = Path(ellipseIn: CGRect(x: -22, y: -76, width: 6, height: 9))
            context.fill(drop, with: .color(Color(red: 0.42, green: 0.78, blue: 1.0)))
        case .bellCard:
            let bell = Text("🔔").font(.system(size: 18))
            context.draw(bell, at: CGPoint(x: 32, y: -74 + sin(phaseTime * 14) * 3))
        case .heartStar:
            let star = Text("🌟").font(.system(size: 17))
            context.draw(star, at: CGPoint(x: 32, y: -74 + sin(phaseTime * 6) * 3))
        case .nightcap:
            var cap = Path()
            cap.move(to: CGPoint(x: -10, y: -82))
            cap.addQuadCurve(to: CGPoint(x: 20, y: -82), control: CGPoint(x: 2, y: -108))
            cap.closeSubpath()
            context.fill(cap, with: .color(Color(red: 0.42, green: 0.52, blue: 0.88)))
            context.fill(Path(ellipseIn: CGRect(x: -1, y: -102, width: 7, height: 7)), with: .color(.white))
        case .confetti:
            break // handled by CatParticleSystem
        }
    }
}
