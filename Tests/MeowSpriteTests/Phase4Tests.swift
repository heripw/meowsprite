import Foundation
import AppKit
import MeowSpriteCore

@MainActor
func runPhase4Tests(_ t: TestRunner) {
    t.suite("Phase 4 — MeowCodeCodec (Poke Friends)") {
        t.test("Encodes and decodes PokePayload across all 3 colors and Unicode/emoji messages") {
            for color in CatColorTheme.allCases {
                let original = PokePayload(
                    senderName: "Heri",
                    catName: "Mochi",
                    catColor: color,
                    accessories: CatAccessoryConfig(collarStyle: .pinkBowTie, headwear: .partyHat, pixelArtMode: false),
                    pose: .guestWave,
                    message: "Semangat ngoding hari ini! 🐾✨",
                    createdAt: Date(timeIntervalSince1970: 1_765_940_000)
                )

                let code = try MeowCodeCodec.encode(original)
                t.assertTrue(code.hasPrefix(MeowCodeCodec.prefix))
                t.assertFalse(code.contains("+"), "MeowCode must be URL-safe")
                t.assertFalse(code.contains("/"), "MeowCode must be URL-safe")

                let decoded = try MeowCodeCodec.decode(code)
                t.assertEqual(decoded, original)
            }
        }

        t.test("Rejects malformed codes and empty messages with typed errors") {
            do {
                _ = try MeowCodeCodec.decode("INVALID-12345")
                t.fail("Expected invalidPrefix error")
            } catch let err as MeowCodeError {
                t.assertEqual(err, .invalidPrefix)
            } catch {
                t.fail("Unexpected error type: \(error)")
            }

            do {
                _ = try MeowCodeCodec.encode(PokePayload(senderName: "A", catName: "B", catColor: .white, message: "   "))
                t.fail("Expected emptyMessage error")
            } catch let err as MeowCodeError {
                t.assertEqual(err, .emptyMessage)
            } catch {
                t.fail("Unexpected error type: \(error)")
            }
        }
    }

    t.suite("Phase 4 — SpritePackManager (Studio PNG/GIF & .catsprite Export/Import)") {
        t.test("Extracts PNG frame, persists pack, resolves NSImage, and round-trips .catsprite export/import") {
            let tempDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("MeowSpriteStudioTest-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tempDir) }

            // Create a valid 16x16 RGBA PNG in memory
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 16,
                pixelsHigh: 16,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )!
            let pngData = rep.representation(using: .png, properties: [:])!

            let frames = try SpritePackManager.extractFrames(from: pngData)
            t.assertEqual(frames.count, 1)

            let manager1 = SpritePackManager(storageDirectory: tempDir)
            let pack = CustomSpritePack(
                name: "Test Neko Pack",
                author: "Heri",
                slots: [.idle: frames, .walk: frames]
            )
            try manager1.savePack(pack)
            t.assertEqual(manager1.packs.count, 1)

            let resolvedImage = manager1.frameImage(packID: pack.id, state: .idleSit, phaseTime: 0.2)
            t.assertTrue(resolvedImage != nil, "Expected valid NSImage from saved sprite pack")

            // Export .catsprite and re-import into a fresh manager
            let exportURL = tempDir.appendingPathComponent("exported.catsprite")
            try manager1.exportPack(id: pack.id, to: exportURL)

            let importDir = tempDir.appendingPathComponent("importedStore", isDirectory: true)
            try FileManager.default.createDirectory(at: importDir, withIntermediateDirectories: true)
            let manager2 = SpritePackManager(storageDirectory: importDir)
            let imported = try manager2.importPack(from: exportURL)
            t.assertEqual(imported.name, "Test Neko Pack")
            t.assertEqual(imported.totalFrameCount, 2)
        }
    }
}
