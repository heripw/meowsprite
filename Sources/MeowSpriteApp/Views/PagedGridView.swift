import SwiftUI
import MeowSpriteCore

/// Reusable paged data grid complying with UI standards (paging, responsive, no nested scrollbars).
struct PagedGridView<Item: Identifiable, RowContent: View>: View {
    let title: String
    let items: [Item]
    let pageSize: Int
    let emptyText: String
    let language: AppLanguage
    @ViewBuilder let rowContent: (Item) -> RowContent

    @State private var currentPage: Int = 0

    private var totalPages: Int {
        max(1, Int(ceil(Double(items.count) / Double(max(1, pageSize)))))
    }

    private var safePage: Int {
        min(currentPage, max(0, totalPages - 1))
    }

    private var pageItems: [Item] {
        guard !items.isEmpty else { return [] }
        let start = safePage * pageSize
        let end = min(items.count, start + pageSize)
        guard start < end else { return [] }
        return Array(items[start..<end])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.headline)
                Spacer()
                Text("\(items.count) " + (language == .indonesian ? "data" : "items"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            if pageItems.isEmpty {
                Text(emptyText)
                    .font(.callout)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 14)
                    .background(Color.secondary.opacity(0.08))
                    .cornerRadius(8)
            } else {
                VStack(spacing: 6) {
                    ForEach(pageItems) { item in
                        rowContent(item)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.secondary.opacity(0.07))
                            .cornerRadius(8)
                    }
                }
            }

            HStack {
                Button {
                    currentPage = max(0, safePage - 1)
                } label: {
                    Label(language == .indonesian ? "Sebelumnya" : "Prev", systemImage: "chevron.left")
                }
                .disabled(safePage == 0)

                Spacer()

                Text((language == .indonesian ? "Halaman" : "Page") + " \(safePage + 1) / \(totalPages)")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                Button {
                    currentPage = min(totalPages - 1, safePage + 1)
                } label: {
                    Label(language == .indonesian ? "Berikutnya" : "Next", systemImage: "chevron.right")
                }
                .disabled(safePage >= totalPages - 1)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}
