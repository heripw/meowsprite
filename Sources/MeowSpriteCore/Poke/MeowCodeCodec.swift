import Foundation

public struct PokePayload: Codable, Equatable, Sendable {
    public let senderName: String
    public let catName: String
    public let catColor: CatColorTheme
    public let accessories: CatAccessoryConfig
    public let pose: CatAnimationState
    public let message: String
    public let createdAt: Date

    public init(
        senderName: String,
        catName: String,
        catColor: CatColorTheme,
        accessories: CatAccessoryConfig = CatAccessoryConfig(),
        pose: CatAnimationState = .guestWave,
        message: String,
        createdAt: Date = Date()
    ) {
        self.senderName = String(senderName.prefix(32))
        self.catName = String(catName.prefix(24))
        self.catColor = catColor
        self.accessories = accessories
        self.pose = pose
        self.message = String(message.prefix(160))
        self.createdAt = createdAt
    }
}

public struct PokeHistoryEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let direction: String // "sent" or "received"
    public let payload: PokePayload
    public let recordedAt: Date

    public init(id: UUID = UUID(), direction: String, payload: PokePayload, recordedAt: Date = Date()) {
        self.id = id
        self.direction = direction
        self.payload = payload
        self.recordedAt = recordedAt
    }
}

public enum MeowCodeError: Error, LocalizedError, Equatable {
    case invalidPrefix
    case malformedBase64
    case invalidPayloadJSON
    case emptyMessage

    public var errorDescription: String? {
        switch self {
        case .invalidPrefix: return "Kode harus diawali dengan MEOW1-"
        case .malformedBase64: return "Format kode MeowCode rusak atau terpotong."
        case .invalidPayloadJSON: return "Isi data MeowCode tidak valid."
        case .emptyMessage: return "Pesan tidak boleh kosong."
        }
    }
}

/// Offline, serverless shareable Poke Friends codec (`MEOW1-<urlSafeBase64>`).
public enum MeowCodeCodec {
    public static let prefix = "MEOW1-"

    public static func encode(_ payload: PokePayload) throws -> String {
        let trimmedMessage = payload.message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedMessage.isEmpty else {
            throw MeowCodeError.emptyMessage
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let jsonData = try encoder.encode(payload)
        let urlSafe = jsonData
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return prefix + urlSafe
    }

    public static func decode(_ code: String) throws -> PokePayload {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.hasPrefix(prefix) else {
            throw MeowCodeError.invalidPrefix
        }
        let rawToken = String(cleaned.dropFirst(prefix.count))
        var standard = rawToken
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = standard.count % 4
        if remainder > 0 {
            standard += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: standard) else {
            throw MeowCodeError.malformedBase64
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        do {
            return try decoder.decode(PokePayload.self, from: data)
        } catch {
            throw MeowCodeError.invalidPayloadJSON
        }
    }
}
