import Foundation
import CoreGraphics
import MeowSpriteCore

func runPhase2Tests(_ t: TestRunner) {
    let bounds = CGRect(x: 0, y: 60, width: 1440, height: 840)

    t.suite("Phase 2 — CursorTrackerEngine Geometry & Gestures") {
        t.test("Cursor ABOVE cat in AppKit coordinates yields positive lookVector.dy") {
            let tracker = CursorTrackerEngine()
            let catHead = CGPoint(x: 500, y: 200)
            let hitRect = CGRect(x: 445, y: 130, width: 110, height: 110)
            let cursorAboveRight = CGPoint(x: 560, y: 280)

            var out = CursorInteractionOutput()
            for i in 0..<15 {
                out = tracker.update(
                    cursor: cursorAboveRight,
                    catHeadCenter: catHead,
                    catHitRect: hitRect,
                    deltaTime: 0.05,
                    timestamp: Double(i) * 0.05
                )
            }
            t.assertTrue(out.lookVector.dx > 0.3, "Expected positive dx when cursor is to the right")
            t.assertTrue(out.lookVector.dy > 0.3, "Expected positive dy when cursor is ABOVE cat (+Y up)")
        }

        t.test("Hovering near cat triggers playful paw-bat state") {
            let tracker = CursorTrackerEngine()
            let catHead = CGPoint(x: 500, y: 200)
            let hitRect = CGRect(x: 445, y: 130, width: 110, height: 110)
            let nearCursor = CGPoint(x: 575, y: 200) // 75 pt away, outside hitRect

            var out = CursorInteractionOutput()
            for i in 0..<12 {
                out = tracker.update(
                    cursor: nearCursor,
                    catHeadCenter: catHead,
                    catHitRect: hitRect,
                    deltaTime: 0.05,
                    timestamp: Double(i) * 0.05
                )
            }
            t.assertTrue(out.shouldBatAtCursor, "Should trigger paw bat after hovering near cat")
        }

        t.test("Rubbing cursor back-and-forth across cat triggers pettedPurr") {
            let tracker = CursorTrackerEngine()
            let catHead = CGPoint(x: 500, y: 200)
            let hitRect = CGRect(x: 445, y: 130, width: 110, height: 110)
            let rubPath: [CGPoint] = [
                CGPoint(x: 470, y: 195),
                CGPoint(x: 525, y: 195),
                CGPoint(x: 472, y: 198),
                CGPoint(x: 528, y: 198),
                CGPoint(x: 475, y: 196)
            ]

            var triggered = false
            for (idx, pt) in rubPath.enumerated() {
                let out = tracker.update(
                    cursor: pt,
                    catHeadCenter: catHead,
                    catHitRect: hitRect,
                    deltaTime: 0.08,
                    timestamp: Double(idx) * 0.12
                )
                if out.triggeredPetting { triggered = true }
            }
            t.assertTrue(triggered, "Back-and-forth cursor rub should trigger petting purr")
        }

        t.test("Polite step-aside returns dodge offset after 3 nearby external clicks") {
            let tracker = CursorTrackerEngine()
            let catCenter = CGPoint(x: 500, y: 200)
            let hitRect = CGRect(x: 445, y: 130, width: 110, height: 110)
            let clickRightOfCat = CGPoint(x: 570, y: 200)

            let r1 = tracker.registerNearbyExternalClick(at: clickRightOfCat, catCenter: catCenter, catHitRect: hitRect, politeStepAsideEnabled: true, timestamp: 1.0)
            let r2 = tracker.registerNearbyExternalClick(at: clickRightOfCat, catCenter: catCenter, catHitRect: hitRect, politeStepAsideEnabled: true, timestamp: 1.4)
            let r3 = tracker.registerNearbyExternalClick(at: clickRightOfCat, catCenter: catCenter, catHitRect: hitRect, politeStepAsideEnabled: true, timestamp: 1.8)

            t.assertTrue(r1 == nil && r2 == nil)
            t.assertTrue(r3 != nil && r3! < 0, "Should dodge left when clicks are on the right")
        }
    }

    t.suite("Phase 2 — CatBehaviorEngine Physics & 4 Movement Modes") {
        t.test("Scruff drag produces pendulum dangleAngle and release falls with gravity to Dock floor") {
            let engine = CatBehaviorEngine(initialPosition: CGPoint(x: 500, y: 60))
            let settings = AppSettings()

            engine.beginDrag(cursor: CGPoint(x: 500, y: 350), scale: 1.0)
            t.assertEqual(engine.state, .draggedDangle)

            // Drag quickly rightward -> pendulum swings
            engine.updateDrag(cursor: CGPoint(x: 580, y: 360), deltaTime: 0.03, screenBounds: bounds, scale: 1.0)
            t.assertTrue(abs(engine.dangleAngle) > 0.01, "Expected pendulum swing angle while dragging")
            t.assertTrue(engine.position.y > bounds.minY + 100)

            // Drop in dockWanderer mode -> falls down to minY and lands happily
            engine.endDrag(mode: .dockWanderer, screenBounds: bounds, scale: 1.0)
            t.assertEqual(engine.state, .fallGravity)

            for i in 0..<80 {
                engine.tick(deltaTime: 1.0 / 60.0, cursorPosition: CGPoint(x: 100, y: 700), screenBounds: bounds, settings: settings, timestamp: Double(i) / 60.0)
            }
            t.assertNear(Double(engine.position.y), Double(bounds.minY), accuracy: 1.5, "Should land on visibleFrame floor")
            t.assertTrue(engine.state == .happyHop || engine.state == .idleSit)
        }

        t.test("Follow Cursor mode chases distant cursor via buttWiggle -> pounce") {
            let engine = CatBehaviorEngine(initialPosition: CGPoint(x: 200, y: 60))
            var settings = AppSettings()
            settings.movementMode = .followCursor

            // Distant cursor 700 pt away triggers buttWiggle anticipation then pounce
            engine.tick(deltaTime: 0.05, cursorPosition: CGPoint(x: 900, y: 300), screenBounds: bounds, settings: settings, timestamp: 0.1)
            t.assertEqual(engine.state, .buttWiggle)

            for i in 1...15 {
                engine.tick(deltaTime: 0.05, cursorPosition: CGPoint(x: 900, y: 300), screenBounds: bounds, settings: settings, timestamp: 0.1 + Double(i) * 0.05)
            }
            t.assertTrue(engine.position.x > 250, "Cat should move toward distant cursor")
        }

        t.test("Fixed Corner mode perches smoothly at chosen corner and clamps inside screenBounds") {
            let engine = CatBehaviorEngine(initialPosition: CGPoint(x: 400, y: 400))
            var settings = AppSettings()
            settings.movementMode = .fixedCorner
            settings.fixedCorner = .bottomRight

            let expected = engine.cornerAnchor(.bottomRight, in: bounds, scale: settings.catScale)
            for i in 0..<240 {
                engine.tick(deltaTime: 1.0 / 30.0, cursorPosition: CGPoint(x: 100, y: 800), screenBounds: bounds, settings: settings, timestamp: Double(i) / 30.0)
            }
            t.assertNear(Double(engine.position.x), Double(expected.x), accuracy: 4.0)
            t.assertNear(Double(engine.position.y), Double(expected.y), accuracy: 4.0)
            t.assertEqual(engine.facing, .left, "Bottom-right perched cat should face inward (left)")
        }

        t.test("Contextual notification animation overrides state and expires cleanly") {
            let engine = CatBehaviorEngine(initialPosition: CGPoint(x: 500, y: 60))
            let settings = AppSettings()
            engine.triggerContextualAnimation(.weatherRainy, duration: 1.2)
            t.assertEqual(engine.state, .weatherRainy)

            for i in 0..<30 {
                engine.tick(deltaTime: 0.05, cursorPosition: CGPoint(x: 100, y: 700), screenBounds: bounds, settings: settings, timestamp: Double(i) * 0.05)
            }
            t.assertTrue(engine.state != .weatherRainy, "Contextual override should expire after duration")
        }
    }
}
