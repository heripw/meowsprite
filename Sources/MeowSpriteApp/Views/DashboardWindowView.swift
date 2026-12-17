import SwiftUI
import MeowSpriteCore

public enum DashboardTab: String, CaseIterable, Identifiable {
    case appearance
    case themes
    case notifications
    case studio
    case poke

    public var id: String { rawValue }

    public func title(language: AppLanguage) -> String {
        switch self {
        case .appearance: return LocalizationProvider.text("tab.appearance", language: language)
        case .themes: return LocalizationProvider.text("tab.themes", language: language)
        case .notifications: return LocalizationProvider.text("tab.notifications", language: language)
        case .studio: return LocalizationProvider.text("tab.studio", language: language)
        case .poke: return LocalizationProvider.text("tab.poke", language: language)
        }
    }

    public var symbol: String {
        switch self {
        case .appearance: return "cat.fill"
        case .themes: return "wand.and.stars"
        case .notifications: return "bell.badge.fill"
        case .studio: return "paintbrush.pointed.fill"
        case .poke: return "paperplane.fill"
        }
    }
}

/// Responsive macOS Dashboard with Top Action Bar, Tab Picker, and strictly 1 main ScrollView.
public struct DashboardWindowView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settingsStore: AppSettingsStore
    @ObservedObject var overlay: OverlayCoordinator
    @ObservedObject var pomodoro: PomodoroEngine

    @State private var selectedTab: DashboardTab = .appearance

    public init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.settingsStore = coordinator.settingsStore
        self.overlay = coordinator.overlay
        self.pomodoro = coordinator.pomodoro
    }

    private var lang: AppLanguage { settingsStore.settings.language }

    public var body: some View {
        VStack(spacing: 0) {
            // TOP ACTION BAR — primary controls immediately accessible at the top
            topActionBar
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            // TAB NAVIGATION BAR
            HStack(spacing: 6) {
                ForEach(DashboardTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.symbol)
                            Text(tab.title(language: lang))
                                .lineLimit(1)
                        }
                        .font(.system(size: 12, weight: selectedTab == tab ? .semibold : .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(selectedTab == tab ? Color.accentColor : Color.secondary.opacity(0.10))
                        .foregroundColor(selectedTab == tab ? .white : .primary)
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.6))

            Divider()

            // SINGLE MAIN SCROLLVIEW (strictly 1 scroll bar on screen)
            ScrollView(.vertical, showsIndicators: true) {
                Group {
                    switch selectedTab {
                    case .appearance:
                        AppearanceTabView(coordinator: coordinator)
                    case .themes:
                        ThemesMovementTabView(coordinator: coordinator)
                    case .notifications:
                        NotificationsTabView(coordinator: coordinator)
                    case .studio:
                        SpriteStudioTabView(coordinator: coordinator)
                    case .poke:
                        PokeFriendsTabView(coordinator: coordinator)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 780, idealWidth: 900, minHeight: 580, idealHeight: 680)
    }

    private var topActionBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                brandBadge
                Spacer(minLength: 8)
                quickColorPills
                Divider().frame(height: 22)
                quickActionButtons
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    brandBadge
                    Spacer()
                    quickColorPills
                }
                quickActionButtons
            }
        }
    }

    private var brandBadge: some View {
        HStack(spacing: 8) {
            Text("🐱")
                .font(.title2)
            VStack(alignment: .leading, spacing: 1) {
                Text("MeowSprite")
                    .font(.headline)
                Text("\(settingsStore.settings.catName) • \(settingsStore.settings.catColor.shortName(language: lang))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var quickColorPills: some View {
        HStack(spacing: 6) {
            ForEach(CatColorTheme.allCases) { color in
                Button {
                    settingsStore.settings.catColor = color
                    settingsStore.settings.activeCustomSpritePackID = nil
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(color.palette.coatPrimary.swiftUIColor)
                            .overlay(Circle().stroke(color.palette.outline.swiftUIColor, lineWidth: 1.5))
                            .frame(width: 12, height: 12)
                        Text(color.shortName(language: lang))
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(settingsStore.settings.catColor == color && settingsStore.settings.activeCustomSpritePackID == nil
                                ? Color.accentColor.opacity(0.22)
                                : Color.secondary.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(settingsStore.settings.catColor == color ? Color.accentColor : Color.clear, lineWidth: 1.5)
                    )
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var quickActionButtons: some View {
        HStack(spacing: 6) {
            Button {
                coordinator.togglePomodoro()
            } label: {
                Label(
                    pomodoro.phase.isRunningPhase
                        ? (pomodoro.phase.formattedBadge ?? LocalizationProvider.text("action.focus.stop", language: lang))
                        : LocalizationProvider.text("action.focus.start", language: lang),
                    systemImage: pomodoro.phase.isRunningPhase ? "stop.circle.fill" : "timer"
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Button {
                overlay.feedFishTreat()
            } label: {
                Label("🐟", systemImage: "heart.fill")
            }
            .help(LocalizationProvider.text("action.feed", language: lang))
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                overlay.toggleGhostMode()
            } label: {
                Label(
                    LocalizationProvider.text("action.ghost", language: lang),
                    systemImage: settingsStore.settings.ghostMode ? "eye.slash.fill" : "eye"
                )
            }
            .buttonStyle(.bordered)
            .tint(settingsStore.settings.ghostMode ? .purple : .secondary)
            .controlSize(.small)

            Button {
                overlay.toggleVisibility()
            } label: {
                Text(overlay.isHidden
                     ? LocalizationProvider.text("action.show", language: lang)
                     : LocalizationProvider.text("action.hide", language: lang))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                settingsStore.settings.language = (lang == .indonesian) ? .english : .indonesian
            } label: {
                Text(lang == .indonesian ? "🇮🇩 ID" : "🇬🇧 EN")
                    .font(.system(size: 11, weight: .bold))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }
}
