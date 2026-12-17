import SwiftUI
import AppKit
import MeowSpriteCore

struct PokeFriendsTabView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settingsStore: AppSettingsStore
    @ObservedObject var transport: LocalPokeTransport

    @State private var outgoingMessage: String = "Halo! Semangat kerjanya ya~ Meow! 🐾"
    @State private var selectedPose: CatAnimationState = .guestWave
    @State private var generatedCode: String = ""
    @State private var incomingCode: String = ""
    @State private var feedbackText: String = ""

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.settingsStore = coordinator.settingsStore
        self.transport = coordinator.localPokeTransport
    }

    private var lang: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Top Poke Actions + 1-Click Demo Visit
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang == .indonesian ? "Poke Friends — Kirim Kucingmu Berkunjung!" : "Poke Friends — Send Your Cat to Visit!")
                        .font(.headline)
                    Text(lang == .indonesian
                         ? "100% tanpa server! Bagikan MeowCode ke teman atau kirim langsung lewat Wi-Fi lokal."
                         : "100% serverless! Share a compact MeowCode or poke friends directly on local Wi-Fi.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(lang == .indonesian ? "🐾 Demo Kunjungan Teman" : "🐾 Demo Friend Visit") {
                    let demoColor: CatColorTheme = settingsStore.settings.catColor == .orange ? .lightGray : .orange
                    let demo = PokePayload(
                        senderName: "NekoFriend",
                        catName: demoColor == .orange ? "Oyen" : "Milo",
                        catColor: demoColor,
                        accessories: CatAccessoryConfig(collarStyle: .pinkBowTie, headwear: .partyHat),
                        pose: .guestWave,
                        message: lang == .indonesian
                            ? "Halo \(settingsStore.settings.ownerDisplayName)! Semangat ya hari ini, jangan lupa minum air! 🐾✨"
                            : "Hi \(settingsStore.settings.ownerDisplayName)! Have an awesome day and stay hydrated! 🐾✨"
                    )
                    coordinator.summonVisitingCat(from: demo, recordDirection: "received")
                    feedbackText = lang == .indonesian ? "🎉 Kucing teman sedang berkunjung ke layarmu!" : "🎉 A visiting friend cat is trotting onto your screen!"
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)

            if !feedbackText.isEmpty {
                Text(feedbackText)
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.14))
                    .cornerRadius(8)
            }

            // Two-column Send & Receive MeowCode
            HStack(alignment: .top, spacing: 14) {
                // Generate MeowCode
                VStack(alignment: .leading, spacing: 10) {
                    Text(lang == .indonesian ? "1. Buat MeowCode untuk Teman" : "1. Create MeowCode for a Friend")
                        .font(.subheadline.bold())

                    TextField(lang == .indonesian ? "Namamu..." : "Your name...", text: $settingsStore.settings.ownerDisplayName)
                        .textFieldStyle(.roundedBorder)

                    TextField(lang == .indonesian ? "Pesan sapaan..." : "Greeting message...", text: $outgoingMessage)
                        .textFieldStyle(.roundedBorder)

                    Picker(lang == .indonesian ? "Pose Kucing" : "Cat Pose", selection: $selectedPose) {
                        Text("👋 Wave").tag(CatAnimationState.guestWave)
                        Text("🎉 Celebrate").tag(CatAnimationState.celebrateConfetti)
                        Text("💕 Purr").tag(CatAnimationState.pettedPurr)
                        Text("💧 Hydrate").tag(CatAnimationState.hydrateDrink)
                    }

                    HStack {
                        Button(lang == .indonesian ? "Buat & Copy MeowCode" : "Generate & Copy Code") {
                            generateAndCopyCode()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }

                    if !generatedCode.isEmpty {
                        Text(generatedCode)
                            .font(.system(size: 10, design: .monospaced))
                            .lineLimit(3)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.1))
                            .cornerRadius(8)
                            .textSelection(.enabled)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(14)

                // Receive MeowCode
                VStack(alignment: .leading, spacing: 10) {
                    Text(lang == .indonesian ? "2. Tempel MeowCode dari Teman" : "2. Paste Friend's MeowCode")
                        .font(.subheadline.bold())

                    TextField("MEOW1-...", text: $incomingCode)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        Button(lang == .indonesian ? "Tempel Clipboard" : "Paste Clipboard") {
                            if let clip = NSPasteboard.general.string(forType: .string) {
                                incomingCode = clip
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(lang == .indonesian ? "Undang Kucing ke Layar!" : "Summon Cat to Screen!") {
                            summonFromIncomingCode()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(incomingCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    Divider()

                    // Opt-in Local Wi-Fi Bonjour Discovery
                    Toggle(lang == .indonesian ? "Aktifkan Poke Wi-Fi Lokal (Bonjour)" : "Enable Local Wi-Fi Poke (Bonjour)", isOn: $settingsStore.settings.localWiFiPokeEnabled)
                        .font(.caption.bold())

                    if settingsStore.settings.localWiFiPokeEnabled {
                        if transport.discoveredPeers.isEmpty {
                            Text(lang == .indonesian ? "Mencari Mac dengan MeowSprite di Wi-Fi yang sama..." : "Searching for nearby Macs running MeowSprite...")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        } else {
                            ForEach(transport.discoveredPeers) { peer in
                                HStack {
                                    Text("💻 \(peer.displayName)")
                                        .font(.caption.bold())
                                    Spacer()
                                    Button("Poke! 🐾") {
                                        let payload = makeCurrentPokePayload()
                                        transport.sendPoke(payload, to: peer)
                                        coordinator.recordPokeHistory(direction: "sent", payload: payload)
                                        feedbackText = "✅ Poke dikirim ke \(peer.displayName)!"
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.mini)
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(14)
            }

            // Paged Poke Visit History Grid
            PagedGridView(
                title: lang == .indonesian ? "Riwayat Kunjungan Poke Friends" : "Poke Friends History",
                items: coordinator.pokeHistory,
                pageSize: 5,
                emptyText: lang == .indonesian ? "Belum ada riwayat Poke Friends." : "No Poke Friends visits yet.",
                language: lang
            ) { entry in
                HStack {
                    Text(entry.direction == "sent" ? "📤" : "📥")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(entry.payload.catName) (\(entry.payload.senderName)) • \(entry.payload.catColor.shortName(language: lang))")
                            .font(.caption.bold())
                        Text(entry.payload.message)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button(lang == .indonesian ? "Ulangi" : "Replay") {
                        coordinator.summonVisitingCat(from: entry.payload, recordDirection: entry.direction)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
        }
    }

    private func makeCurrentPokePayload() -> PokePayload {
        let s = settingsStore.settings
        return PokePayload(
            senderName: s.ownerDisplayName.isEmpty ? "Friend" : s.ownerDisplayName,
            catName: s.catName.isEmpty ? "Mochi" : s.catName,
            catColor: s.catColor,
            accessories: s.accessories,
            pose: selectedPose,
            message: outgoingMessage
        )
    }

    private func generateAndCopyCode() {
        let payload = makeCurrentPokePayload()
        do {
            let code = try MeowCodeCodec.encode(payload)
            generatedCode = code
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(code, forType: .string)
            coordinator.recordPokeHistory(direction: "sent", payload: payload)
            feedbackText = lang == .indonesian
                ? "✅ MeowCode berhasil disalin ke clipboard! Kirim ke temanmu."
                : "✅ MeowCode copied to clipboard! Share it with a friend."
        } catch {
            feedbackText = "❌ \(error.localizedDescription)"
        }
    }

    private func summonFromIncomingCode() {
        do {
            let payload = try MeowCodeCodec.decode(incomingCode)
            coordinator.summonVisitingCat(from: payload, recordDirection: "received")
            incomingCode = ""
            feedbackText = "🎉 \(payload.catName) (\(payload.senderName)) sedang datang menyapamu!"
        } catch {
            feedbackText = "❌ \(error.localizedDescription)"
        }
    }
}
