import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MeowSpriteCore

struct SpriteStudioTabView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settingsStore: AppSettingsStore
    @ObservedObject var packManager: SpritePackManager

    @State private var draftPackName: String = "Kucing Customku"
    @State private var draftSlots: [SpriteStudioSlot: [SpriteFrameData]] = [:]
    @State private var statusBanner: String = ""

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.settingsStore = coordinator.settingsStore
        self.packManager = coordinator.spritePackManager
    }

    private var lang: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Top Studio Status & Quick Actions
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang == .indonesian ? "MeowSprite Studio — Buat & Import Sprite Custom" : "MeowSprite Studio — Create & Import Custom Sprites")
                        .font(.headline)
                    Text(lang == .indonesian
                         ? "Import file GIF animasi atau PNG untuk setiap aksi, lalu simpan atau bagikan sebagai file .catsprite."
                         : "Import animated GIFs or PNGs per state, then activate or share as portable .catsprite packs.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if settingsStore.settings.activeCustomSpritePackID != nil {
                    Button(lang == .indonesian ? "Kembali ke Kucing Chibi Bawaan" : "Use Built-in Chibi Cat") {
                        settingsStore.settings.activeCustomSpritePackID = nil
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                Button(lang == .indonesian ? "Import .catsprite" : "Import .catsprite") {
                    importCatSpriteFile()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)

            if !statusBanner.isEmpty {
                Text(statusBanner)
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.14))
                    .cornerRadius(8)
            }

            // Create New Sprite Pack Builder
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    TextField(lang == .indonesian ? "Nama Sprite Pack..." : "Sprite pack name...", text: $draftPackName)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 280)
                    Spacer()
                    Button(lang == .indonesian ? "Simpan & Aktifkan Pack" : "Save & Activate Pack") {
                        saveDraftPack()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(draftSlots.values.allSatisfy { $0.isEmpty })
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    ForEach(SpriteStudioSlot.allCases) { slot in
                        VStack(spacing: 8) {
                            Text(slot.displayName(language: lang))
                                .font(.caption.bold())
                            let frames = draftSlots[slot] ?? []
                            if let first = frames.first,
                               let data = Data(base64Encoded: first.pngBase64),
                               let img = NSImage(data: data) {
                                Image(nsImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 64, height: 64)
                                Text("\(frames.count) frame")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            } else {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.secondary.opacity(0.12))
                                    .frame(width: 64, height: 64)
                                    .overlay(Image(systemName: "photo.badge.plus").foregroundColor(.secondary))
                                Text(lang == .indonesian ? "Belum diisi" : "Empty")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }

                            Button(lang == .indonesian ? "Pilih GIF / PNG" : "Pick GIF / PNG") {
                                pickImageForSlot(slot)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(Color.secondary.opacity(0.06))
                        .cornerRadius(10)
                    }
                }
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(14)

            // Paged Saved Sprite Packs Grid
            PagedGridView(
                title: lang == .indonesian ? "Koleksi Custom Sprite Pack" : "Saved Custom Sprite Packs",
                items: packManager.packs,
                pageSize: 4,
                emptyText: lang == .indonesian
                    ? "Belum ada custom sprite pack. Upload GIF/PNG di atas atau import file .catsprite!"
                    : "No custom sprite packs yet. Import a GIF/PNG above or load a .catsprite file!",
                language: lang
            ) { pack in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("🎨 \(pack.name)").font(.subheadline.bold())
                            if settingsStore.settings.activeCustomSpritePackID == pack.id {
                                Text("ACTIVE")
                                    .font(.system(size: 9, weight: .bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.green.opacity(0.2))
                                    .foregroundColor(.green)
                                    .cornerRadius(4)
                            }
                        }
                        Text("\(pack.totalFrameCount) frames • \(pack.author)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(settingsStore.settings.activeCustomSpritePackID == pack.id
                           ? (lang == .indonesian ? "Nonaktifkan" : "Deactivate")
                           : (lang == .indonesian ? "Pakai" : "Use")) {
                        if settingsStore.settings.activeCustomSpritePackID == pack.id {
                            settingsStore.settings.activeCustomSpritePackID = nil
                        } else {
                            settingsStore.settings.activeCustomSpritePackID = pack.id
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button(lang == .indonesian ? "Export" : "Export") {
                        exportPackFile(pack)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button(role: .destructive) {
                        if settingsStore.settings.activeCustomSpritePackID == pack.id {
                            settingsStore.settings.activeCustomSpritePackID = nil
                        }
                        packManager.deletePack(id: pack.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func pickImageForSlot(_ slot: SpriteStudioSlot) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.gif, .png, .jpeg]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            let frames = try SpritePackManager.extractFrames(from: data)
            draftSlots[slot] = frames
            statusBanner = "✅ \(slot.displayName(language: lang)): \(frames.count) frame berhasil diimpor."
        } catch {
            statusBanner = "❌ \(error.localizedDescription)"
        }
    }

    private func saveDraftPack() {
        let name = draftPackName.trimmingCharacters(in: .whitespacesAndNewlines)
        let pack = CustomSpritePack(
            name: name.isEmpty ? "Custom Cat" : name,
            author: settingsStore.settings.ownerDisplayName,
            slots: draftSlots
        )
        do {
            try packManager.savePack(pack)
            settingsStore.settings.activeCustomSpritePackID = pack.id
            draftSlots = [:]
            statusBanner = "✅ Sprite pack '\(pack.name)' tersimpan dan aktif di layar!"
        } catch {
            statusBanner = "❌ \(error.localizedDescription)"
        }
    }

    private func exportPackFile(_ pack: CustomSpritePack) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(pack.name).catsprite"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try packManager.exportPack(id: pack.id, to: url)
            statusBanner = "✅ Berhasil export ke \(url.lastPathComponent)"
        } catch {
            statusBanner = "❌ \(error.localizedDescription)"
        }
    }

    private func importCatSpriteFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .data]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let imported = try packManager.importPack(from: url)
            settingsStore.settings.activeCustomSpritePackID = imported.id
            statusBanner = "✅ Berhasil import '\(imported.name)'!"
        } catch {
            statusBanner = "❌ \(error.localizedDescription)"
        }
    }
}
