import Foundation
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers
import AppKit

public struct SpriteFrameData: Codable, Equatable, Sendable {
    public let pngBase64: String
    public let durationSeconds: Double

    public init(pngBase64: String, durationSeconds: Double = 0.12) {
        self.pngBase64 = pngBase64
        self.durationSeconds = max(0.04, durationSeconds)
    }
}

public struct CustomSpritePack: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var author: String
    public var createdAt: Date
    public var slots: [SpriteStudioSlot: [SpriteFrameData]]

    public init(
        id: UUID = UUID(),
        name: String,
        author: String = "User",
        createdAt: Date = Date(),
        slots: [SpriteStudioSlot: [SpriteFrameData]] = [:]
    ) {
        self.id = id
        self.name = name
        self.author = author
        self.createdAt = createdAt
        self.slots = slots
    }

    public var totalFrameCount: Int {
        slots.values.reduce(0) { $0 + $1.count }
    }
}

public enum SpritePackError: Error, LocalizedError {
    case unreadableImageData
    case emptyPack
    case packNotFound
    case invalidArchiveFormat

    public var errorDescription: String? {
        switch self {
        case .unreadableImageData: return "File gambar/GIF tidak dapat dibaca."
        case .emptyPack: return "Sprite pack belum memiliki frame gambar."
        case .packNotFound: return "Sprite pack tidak ditemukan."
        case .invalidArchiveFormat: return "Format file .catsprite tidak valid."
        }
    }
}

/// Manages custom GIF/PNG frame extraction, local persistence, and portable `.catsprite` export/import.
@MainActor
public final class SpritePackManager: ObservableObject {
    @Published public private(set) var packs: [CustomSpritePack] = []

    private let storageDirectory: URL
    private var decodedImageCache: [String: [NSImage]] = [:]

    public init(storageDirectory: URL? = nil) {
        if let dir = storageDirectory {
            self.storageDirectory = dir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.storageDirectory = appSupport
                .appendingPathComponent("MeowSprite", isDirectory: true)
                .appendingPathComponent("SpritePacks", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: self.storageDirectory, withIntermediateDirectories: true)
        loadAllPacks()
    }

    public func loadAllPacks() {
        decodedImageCache.removeAll()
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: storageDirectory,
            includingPropertiesForKeys: nil
        ) else {
            packs = []
            return
        }

        var loaded: [CustomSpritePack] = []
        for url in urls where url.pathExtension == "catsprite" {
            if let data = try? Data(contentsOf: url),
               let pack = try? JSONDecoder().decode(CustomSpritePack.self, from: data) {
                loaded.append(pack)
            }
        }
        packs = loaded.sorted(by: { $0.createdAt > $1.createdAt })
    }

    /// Extracts 1 or more animation frames from a PNG, JPEG, or animated GIF `Data` blob.
    public static func extractFrames(from imageData: Data) throws -> [SpriteFrameData] {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else {
            throw SpritePackError.unreadableImageData
        }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else {
            throw SpritePackError.unreadableImageData
        }

        var frames: [SpriteFrameData] = []
        for idx in 0..<min(count, 48) {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, idx, nil) else { continue }
            let duration = frameDuration(source: source, index: idx)
            guard let pngData = encodePNG(cgImage: cgImage) else { continue }
            frames.append(SpriteFrameData(
                pngBase64: pngData.base64EncodedString(),
                durationSeconds: duration
            ))
        }

        guard !frames.isEmpty else {
            throw SpritePackError.unreadableImageData
        }
        return frames
    }

    public func savePack(_ pack: CustomSpritePack) throws {
        let fileURL = storageDirectory.appendingPathComponent("\(pack.id.uuidString).catsprite")
        let data = try JSONEncoder().encode(pack)
        try data.write(to: fileURL, options: .atomic)
        decodedImageCache = decodedImageCache.filter { !$0.key.hasPrefix(pack.id.uuidString) }
        if let idx = packs.firstIndex(where: { $0.id == pack.id }) {
            packs[idx] = pack
        } else {
            packs.insert(pack, at: 0)
        }
    }

    public func deletePack(id: UUID) {
        let fileURL = storageDirectory.appendingPathComponent("\(id.uuidString).catsprite")
        try? FileManager.default.removeItem(at: fileURL)
        packs.removeAll { $0.id == id }
        decodedImageCache = decodedImageCache.filter { !$0.key.hasPrefix(id.uuidString) }
    }

    public func exportPack(id: UUID, to destinationURL: URL) throws {
        guard let pack = packs.first(where: { $0.id == id }) else {
            throw SpritePackError.packNotFound
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(pack)
        try data.write(to: destinationURL, options: .atomic)
    }

    @discardableResult
    public func importPack(from sourceURL: URL) throws -> CustomSpritePack {
        let data = try Data(contentsOf: sourceURL)
        guard var pack = try? JSONDecoder().decode(CustomSpritePack.self, from: data) else {
            throw SpritePackError.invalidArchiveFormat
        }
        guard pack.totalFrameCount > 0 else {
            throw SpritePackError.emptyPack
        }
        // Ensure unique ID if importing duplicate pack name
        if packs.contains(where: { $0.id == pack.id }) {
            pack = CustomSpritePack(
                id: UUID(),
                name: pack.name,
                author: pack.author,
                createdAt: Date(),
                slots: pack.slots
            )
        }
        try savePack(pack)
        return pack
    }

    /// Resolves the appropriate `NSImage` frame for a given custom pack, animation state, and phase time.
    public func frameImage(packID: UUID, state: CatAnimationState, phaseTime: Double) -> NSImage? {
        guard let pack = packs.first(where: { $0.id == packID }) else { return nil }
        let slot = state.studioSlot
        let chosenSlot: SpriteStudioSlot
        if let frames = pack.slots[slot], !frames.isEmpty {
            chosenSlot = slot
        } else if let fallback = pack.slots[.idle], !fallback.isEmpty {
            chosenSlot = .idle
        } else if let firstNonEmpty = pack.slots.first(where: { !$0.value.isEmpty })?.key {
            chosenSlot = firstNonEmpty
        } else {
            return nil
        }

        let cacheKey = "\(packID.uuidString)-\(chosenSlot.rawValue)"
        let images: [NSImage]
        if let cached = decodedImageCache[cacheKey] {
            images = cached
        } else {
            let frames = pack.slots[chosenSlot] ?? []
            let decoded = frames.compactMap { frame -> NSImage? in
                guard let data = Data(base64Encoded: frame.pngBase64) else { return nil }
                return NSImage(data: data)
            }
            decodedImageCache[cacheKey] = decoded
            images = decoded
        }

        guard !images.isEmpty else { return nil }
        let frames = pack.slots[chosenSlot] ?? []
        let avgDuration = max(0.06, frames.first?.durationSeconds ?? 0.14)
        let idx = Int(phaseTime / avgDuration) % images.count
        return images[idx]
    }

    private static func frameDuration(source: CGImageSource, index: Int) -> Double {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gifDict = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] else {
            return 0.14
        }
        if let unclamped = gifDict[kCGImagePropertyGIFUnclampedDelayTime] as? Double, unclamped >= 0.02 {
            return unclamped
        }
        if let clamped = gifDict[kCGImagePropertyGIFDelayTime] as? Double, clamped >= 0.02 {
            return clamped
        }
        return 0.12
    }

    private static func encodePNG(cgImage: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }
}
