import SwiftUI
import MeowSpriteCore

struct ThemesMovementTabView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settingsStore: AppSettingsStore

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.settingsStore = coordinator.settingsStore
    }

    private var lang: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Smart Themes Section
            VStack(alignment: .leading, spacing: 10) {
                Text(lang == .indonesian ? "Smart Themes (Preset Ruang Kerja)" : "Smart Themes (Workspace Presets)")
                    .font(.headline)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(SmartThemePreset.allCases) { preset in
                        Button {
                            settingsStore.applySmartTheme(preset)
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: preset.symbolName)
                                    .font(.title2)
                                    .foregroundColor(settingsStore.settings.activeSmartTheme == preset ? .accentColor : .secondary)
                                    .frame(width: 28)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(preset.displayName(language: lang))
                                        .font(.subheadline.bold())
                                        .foregroundColor(.primary)
                                    Text(preset.descriptionText(language: lang))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(settingsStore.settings.activeSmartTheme == preset
                                          ? Color.accentColor.opacity(0.14)
                                          : Color.secondary.opacity(0.06))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(settingsStore.settings.activeSmartTheme == preset
                                            ? Color.accentColor
                                            : Color.primary.opacity(0.08), lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)

            // 4 Movement Modes
            VStack(alignment: .leading, spacing: 10) {
                Text(lang == .indonesian ? "Mode Pergerakan Kucing" : "Cat Movement Modes")
                    .font(.headline)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(MovementMode.allCases) { mode in
                        Button {
                            settingsStore.settings.movementMode = mode
                            settingsStore.settings.activeSmartTheme = .custom
                            if mode == .fixedCorner {
                                let bounds = OverlayCoordinator.targetScreenBounds(displayID: settingsStore.settings.selectedDisplayID)
                                coordinator.overlay.engine.teleportToCorner(
                                    settingsStore.settings.fixedCorner,
                                    in: bounds,
                                    scale: settingsStore.settings.catScale
                                )
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(mode.displayName(language: lang))
                                    .font(.subheadline.bold())
                                    .foregroundColor(.primary)
                                Text(mode.subtitle(language: lang))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(settingsStore.settings.movementMode == mode
                                          ? Color.accentColor.opacity(0.14)
                                          : Color.secondary.opacity(0.06))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(settingsStore.settings.movementMode == mode
                                            ? Color.accentColor
                                            : Color.primary.opacity(0.08), lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if settingsStore.settings.movementMode == .fixedCorner {
                    HStack {
                        Text(lang == .indonesian ? "Pilih Pojok Layar:" : "Preferred Corner:")
                            .font(.subheadline)
                        Picker("", selection: $settingsStore.settings.fixedCorner) {
                            ForEach(ScreenCorner.allCases) { corner in
                                Text(corner.displayName(language: lang)).tag(corner)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: settingsStore.settings.fixedCorner) { _, newCorner in
                            let bounds = OverlayCoordinator.targetScreenBounds(displayID: settingsStore.settings.selectedDisplayID)
                            coordinator.overlay.engine.teleportToCorner(
                                newCorner,
                                in: bounds,
                                scale: settingsStore.settings.catScale
                            )
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)

            // Cursor Interaction & Ergonomics Toggles
            VStack(alignment: .leading, spacing: 10) {
                Text(lang == .indonesian ? "Interaksi Kursor & Kenyamanan Kerja" : "Cursor Interactions & Ergonomics")
                    .font(.headline)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 10) {
                    Toggle(lang == .indonesian ? "🎯 Mode Mainan Laser (Kejar Kursor Aktif)" : "🎯 Laser Toy Mode (Active Cursor Chase)", isOn: $settingsStore.settings.laserToyMode)
                    Toggle(lang == .indonesian ? "👻 Ghost Mode (100% Tembus Klik • ⌥⌘G)" : "👻 Ghost Mode (100% Click-Through • ⌥⌘G)", isOn: $settingsStore.settings.ghostMode)
                    Toggle(lang == .indonesian ? "🐾 Menyingkir Sopan saat Klik Dekat Kucing" : "🐾 Polite Step-Aside on Nearby Clicks", isOn: $settingsStore.settings.politeStepAside)
                    Toggle(lang == .indonesian ? "⚡ Aktifkan Zoomies (Lompat Senang)" : "⚡ Enable Playful Zoomies", isOn: $settingsStore.settings.zoomiesEnabled)
                    Toggle(lang == .indonesian ? "🖥️ Sembunyikan Otomatis di Fullscreen" : "🖥️ Auto-Hide in Fullscreen Apps", isOn: $settingsStore.settings.pauseInFullscreen)
                    Toggle(lang == .indonesian ? "🔕 Senyapkan Bubble Non-Kritis (DND)" : "🔕 Suppress Non-Urgent Bubbles (DND)", isOn: $settingsStore.settings.suppressNonUrgentBubbles)
                }
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)
        }
    }
}
