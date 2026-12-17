import Foundation
import MeowSpriteCore

@MainActor
func runPhase1Tests(_ t: TestRunner) {
    t.suite("Phase 1 — CatColorTheme Palettes") {
        t.test("Supports exactly 3 requested colors: white, orange, lightGray") {
            t.assertEqual(CatColorTheme.allCases.count, 3)
            t.assertEqual(CatColorTheme.allCases, [.white, .orange, .lightGray])
        }

        t.test("White cat palette matches snowy white coat and blue eyes") {
            let p = CatColorTheme.white.palette
            t.assertEqual(p.coatPrimary.hexString, "#FFFFFF")
            t.assertEqual(p.eyeIris.hexString, "#5CC8FF")
            t.assertFalse(p.hasTabbyStripes)
        }

        t.test("Orange cat palette has warm ginger tabby stripes") {
            let p = CatColorTheme.orange.palette
            t.assertEqual(p.coatPrimary.hexString, "#FF9F43")
            t.assertEqual(p.coatStripe.hexString, "#D35400")
            t.assertTrue(p.hasTabbyStripes)
        }

        t.test("Light gray cat palette has misty silver coat and golden eyes") {
            let p = CatColorTheme.lightGray.palette
            t.assertEqual(p.coatPrimary.hexString, "#D2DAE2")
            t.assertEqual(p.eyeIris.hexString, "#F7B731")
            t.assertTrue(p.hasTabbyStripes)
        }

        t.test("Localized display names exist for ID and EN") {
            t.assertEqual(CatColorTheme.white.shortName(language: .indonesian), "Putih")
            t.assertEqual(CatColorTheme.orange.shortName(language: .indonesian), "Orange")
            t.assertEqual(CatColorTheme.lightGray.shortName(language: .indonesian), "Abu-abu Muda")
            t.assertEqual(CatColorTheme.lightGray.shortName(language: .english), "Light Gray")
        }
    }

    t.suite("Phase 1 — SmartTheme & AppSettingsStore Persistence") {
        t.test("SmartTheme.gaming enables Ghost Mode and suppresses non-urgent bubbles") {
            var s = AppSettings()
            SmartThemePreset.gaming.apply(to: &s)
            t.assertEqual(s.activeSmartTheme, .gaming)
            t.assertEqual(s.movementMode, .fixedCorner)
            t.assertTrue(s.ghostMode)
            t.assertTrue(s.suppressNonUrgentBubbles)
            t.assertTrue(s.systemMonitorEnabled)
        }

        t.test("SmartTheme.chill enables followCursor and zoomies") {
            var s = AppSettings()
            SmartThemePreset.chill.apply(to: &s)
            t.assertEqual(s.movementMode, .followCursor)
            t.assertTrue(s.zoomiesEnabled)
            t.assertFalse(s.ghostMode)
        }

        t.test("AppSettingsStore round-trips settings in isolated UserDefaults") {
            let suiteName = "meowsprite.test.\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suiteName)!
            defer { defaults.removePersistentDomain(forName: suiteName) }

            let store1 = AppSettingsStore(userDefaults: defaults, storageKey: "test_key")
            store1.settings.catColor = .orange
            store1.settings.catName = "Oyen"
            store1.settings.catScale = 1.4
            store1.settings.language = .english
            store1.settings.accessories.collarStyle = .pinkBowTie

            let store2 = AppSettingsStore(userDefaults: defaults, storageKey: "test_key")
            t.assertEqual(store2.settings.catColor, .orange)
            t.assertEqual(store2.settings.catName, "Oyen")
            t.assertNear(store2.settings.catScale, 1.4)
            t.assertEqual(store2.settings.language, .english)
            t.assertEqual(store2.settings.accessories.collarStyle, .pinkBowTie)
        }
    }

    t.suite("Phase 1 — Localization & Animation States") {
        t.test("Bilingual dictionary and 15+ daily quotes work in ID and EN") {
            t.assertEqual(LocalizationProvider.text("action.focus.start", language: .indonesian), "Mulai Fokus")
            t.assertEqual(LocalizationProvider.text("action.focus.start", language: .english), "Start Focus")
            t.assertTrue(LocalizationProvider.dailyQuotes.count >= 15)
            t.assertFalse(LocalizationProvider.randomQuote(language: .indonesian, index: 0).isEmpty)
            t.assertFalse(LocalizationProvider.randomQuote(language: .english, index: 0).isEmpty)
        }

        t.test("CatAnimationState exposes contextual props and adaptive FPS") {
            t.assertEqual(CatAnimationState.sleepZzz.preferredFPS, 12)
            t.assertEqual(CatAnimationState.runChase.preferredFPS, 60)
            t.assertEqual(CatAnimationState.hydrateDrink.contextualProp, .waterCup)
            t.assertEqual(CatAnimationState.weatherRainy.contextualProp, .umbrella)
            t.assertEqual(CatAnimationState.cpuOverheat.contextualProp, .handFan)
            t.assertTrue(CatAnimationState.allCases.count >= 29)
        }
    }
}

let runner = TestRunner()
MainActor.assumeIsolated {
    runPhase1Tests(runner)
    runPhase3Tests(runner)
    runPhase4Tests(runner)
}
runPhase2Tests(runner)
runner.finishAndExit()
