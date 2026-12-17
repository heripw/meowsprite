import SwiftUI
import Combine
import MeowSpriteCore

struct AppearanceTabView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settingsStore: AppSettingsStore
    @ObservedObject var launchAtLogin: LaunchAtLoginManager

    @State private var previewState: CatAnimationState = .idleSit
    @State private var previewPhase: Double = 0.0
    private let previewParticles = CatParticleSystem()
    private let previewTimer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.settingsStore = coordinator.settingsStore
        self.launchAtLogin = coordinator.launchAtLogin
    }

    private var lang: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Live Interactive Preview Card
            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                LinearGradient(
                                    colors: [Color.accentColor.opacity(0.12), Color.secondary.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        CatCharacterCanvasView(
                            colorTheme: settingsStore.settings.catColor,
                            accessories: settingsStore.settings.accessories,
                            state: previewState,
                            facing: .right,
                            lookVector: CGVector(dx: sin(previewPhase * 1.4) * 0.65, dy: cos(previewPhase * 1.1) * 0.45),
                            dangleAngle: sin(previewPhase * 4.0) * 0.25,
                            phaseTime: previewPhase,
                            scale: 1.35,
                            particles: previewParticles
                        )
                    }
                    .frame(width: 220, height: 190)

                    // Quick animation preview buttons
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 6)], spacing: 6) {
                        previewChip("Idle", .idleSit)
                        previewChip("Walk", .walk)
                        previewChip("Purr ♥", .pettedPurr)
                        previewChip("Bat 🐾", .cursorBat)
                        previewChip("Drag", .draggedDangle)
                        previewChip("Sleep", .sleepZzz)
                        previewChip("Rain", .weatherRainy)
                        previewChip("Study", .focusStudy)
                    }
                    .frame(width: 220)
                }

                // Right Column: 3 Coat Color Cards + Name + Accessories
                VStack(alignment: .leading, spacing: 14) {
                    Text(lang == .indonesian ? "Pilih Warna Kucing" : "Choose Cat Coat Color")
                        .font(.headline)

                    HStack(spacing: 10) {
                        ForEach(CatColorTheme.allCases) { color in
                            Button {
                                settingsStore.settings.catColor = color
                                settingsStore.settings.activeCustomSpritePackID = nil
                            } label: {
                                VStack(spacing: 8) {
                                    ZStack {
                                        Circle()
                                            .fill(color.palette.coatPrimary.swiftUIColor)
                                            .frame(width: 42, height: 42)
                                            .overlay(Circle().stroke(color.palette.outline.swiftUIColor, lineWidth: 2.2))
                                        if color.palette.hasTabbyStripes {
                                            Text("≡")
                                                .font(.system(size: 16, weight: .bold))
                                                .foregroundColor(color.palette.coatStripe.swiftUIColor)
                                        }
                                    }
                                    Text(color.shortName(language: lang))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.primary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(settingsStore.settings.catColor == color
                                              ? Color.accentColor.opacity(0.16)
                                              : Color(nsColor: .controlBackgroundColor))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(settingsStore.settings.catColor == color
                                                ? Color.accentColor
                                                : Color.primary.opacity(0.1), lineWidth: 1.8)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Name & Accessories
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(lang == .indonesian ? "Nama Kucing" : "Cat Name")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            TextField("Mochi", text: $settingsStore.settings.catName)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(lang == .indonesian ? "Kalung / Pita" : "Collar / Bow")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Picker("", selection: $settingsStore.settings.accessories.collarStyle) {
                                ForEach(CollarStyle.allCases) { style in
                                    Text(style.displayName(language: lang)).tag(style)
                                }
                            }
                            .labelsHidden()
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(lang == .indonesian ? "Aksesoris Kepala" : "Headwear")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Picker("", selection: $settingsStore.settings.accessories.headwear) {
                                ForEach(HeadwearStyle.allCases) { hw in
                                    Text(hw.displayName(language: lang)).tag(hw)
                                }
                            }
                            .labelsHidden()
                        }
                    }

                    Toggle(
                        lang == .indonesian ? "Mode Pixel-Art Retro (Filter Opsional)" : "Retro Pixel-Art Filter (Optional)",
                        isOn: $settingsStore.settings.accessories.pixelArtMode
                    )
                }
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)

            // Scale, Opacity, Display & System Preferences
            VStack(alignment: .leading, spacing: 12) {
                Text(lang == .indonesian ? "Ukuran, Layar & Preferensi Aplikasi" : "Scale, Display & App Preferences")
                    .font(.headline)

                HStack {
                    Text(lang == .indonesian ? "Ukuran Kucing" : "Cat Size")
                        .frame(width: 150, alignment: .leading)
                    Slider(value: $settingsStore.settings.catScale, in: 0.5...2.0, step: 0.05)
                    Text("\(Int(round(settingsStore.settings.catScale * 100)))%")
                        .font(.system(.body, design: .monospaced))
                        .frame(width: 48, alignment: .trailing)
                }

                HStack {
                    Text(lang == .indonesian ? "Transparansi (Opacity)" : "Opacity")
                        .frame(width: 150, alignment: .leading)
                    Slider(value: $settingsStore.settings.catOpacity, in: 0.3...1.0, step: 0.05)
                    Text("\(Int(round(settingsStore.settings.catOpacity * 100)))%")
                        .font(.system(.body, design: .monospaced))
                        .frame(width: 48, alignment: .trailing)
                }

                HStack {
                    Text(lang == .indonesian ? "Monitor Aktif" : "Active Display")
                        .frame(width: 150, alignment: .leading)
                    Picker("", selection: $settingsStore.settings.selectedDisplayID) {
                        Text(lang == .indonesian ? "Monitor Utama (Auto)" : "Primary Display (Auto)").tag(UInt32(0))
                        ForEach(OverlayCoordinator.availableScreens(), id: \.id) { screen in
                            Text(screen.name).tag(screen.id)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                    Spacer()
                }

                Divider()

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 10) {
                    Toggle(lang == .indonesian ? "Senyapkan Suara Efek" : "Mute Sound Effects", isOn: $settingsStore.settings.muteSounds)
                    Toggle(lang == .indonesian ? "Tampilkan Ikon di Dock" : "Show Icon in Dock", isOn: $settingsStore.settings.showDockIcon)
                    Toggle(lang == .indonesian ? "Kirim Notifikasi macOS Cadangan" : "Send macOS System Banner Fallback", isOn: $settingsStore.settings.sendSystemNotificationFallback)
                    Toggle(
                        lang == .indonesian ? "Jalankan Saat Login (Launch at Login)" : "Launch at Login",
                        isOn: Binding(
                            get: { launchAtLogin.isEnabled },
                            set: { launchAtLogin.setEnabled($0) }
                        )
                    )
                    .disabled(!launchAtLogin.isSupportedInCurrentRunMode)
                }
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)
        }
        .onReceive(previewTimer) { _ in
            previewPhase += 1.0 / 30.0
            previewParticles.update(deltaTime: 1.0 / 30.0, state: previewState, origin: CGPoint(x: 110, y: 115))
        }
    }

    private func previewChip(_ title: String, _ state: CatAnimationState) -> some View {
        Button {
            previewState = state
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(previewState == state ? Color.accentColor : Color.secondary.opacity(0.14))
                .foregroundColor(previewState == state ? .white : .primary)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}
