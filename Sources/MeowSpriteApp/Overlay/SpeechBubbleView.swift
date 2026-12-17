import SwiftUI
import UserNotifications
import MeowSpriteCore

public struct SpeechBubbleView: View {
    public let payload: SpeechBubblePayload
    public let language: AppLanguage
    public let onDismiss: () -> Void
    public let onSnooze: () -> Void

    public init(
        payload: SpeechBubblePayload,
        language: AppLanguage,
        onDismiss: @escaping () -> Void,
        onSnooze: @escaping () -> Void
    ) {
        self.payload = payload
        self.language = language
        self.onDismiss = onDismiss
        self.onSnooze = onSnooze
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                Text(payload.title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            Text(payload.message)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundColor(.primary.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(4)

            HStack(spacing: 8) {
                if payload.canSnooze {
                    Button(action: onSnooze) {
                        Label(
                            LocalizationProvider.text("action.snooze", language: language),
                            systemImage: "clock.arrow.circlepath"
                        )
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.16))
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button(action: onDismiss) {
                    Text(LocalizationProvider.text("action.done", language: language))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: 280)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial)
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.14), lineWidth: 1)
        )
        .overlay(alignment: .bottom) {
            BubblePointerTriangle()
                .fill(.regularMaterial)
                .frame(width: 14, height: 8)
                .offset(y: 7)
        }
    }
}

struct BubblePointerTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Bundle-guarded macOS UNUserNotificationCenter fallback (never crashes when run via `swift run`).
public enum SystemNotificationFallback {
    public static var isAvailable: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    public static func requestPermissionIfBundled() {
        guard isAvailable else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    public static func deliverIfEnabled(_ payload: SpeechBubblePayload, enabled: Bool) {
        guard enabled && isAvailable else { return }
        let content = UNMutableNotificationContent()
        content.title = payload.title
        content.body = payload.message
        content.sound = .default
        let request = UNNotificationRequest(identifier: payload.id.uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
