import SwiftUI

/// The list of word books to download. Tapping one downloads it and hands it to the same preview as an imported file
struct BookShopPage: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    let found: (ImportedBook) -> Void

    @State private var catalog: BookShop.Catalog? = nil
    @State private var error: String? = nil
    @State private var loading: String? = nil       // id of the book being downloaded
    @State private var failed: String? = nil

    var body: some View {
        SettingsPage(title: T("下载词书", "Download word books")) {
            if let c = catalog {
                Section {
                    ForEach(c.books) { row($0) }
                } footer: {
                    Text(T(c.source, c.sourceEn)).foregroundStyle(Theme.sub)
                }
            } else if let e = error {
                Section {
                    Text(e).foregroundStyle(Theme.ink)
                    Button(T("再试一次", "Try again")) { Task { await load() } }
                }
            } else {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text(T("正在读取列表", "Loading the list")).foregroundStyle(Theme.sub)
                    }
                }
            }
        }
        .task { if catalog == nil { await load() } }
        .alert(failed ?? "", isPresented: Binding(get: { failed != nil }, set: { if !$0 { failed = nil } })) {
            Button(T("好", "OK")) { failed = nil }
        }
    }

    private func row(_ e: BookShop.Entry) -> some View {
        let have = store.shelf.books.contains { $0.id == e.shelfID }
        return Button {
            loading = e.id
            Task {
                do { found(try await BookShop.download(e)) } catch { failed = error.localizedDescription }
                loading = nil
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(e.title).foregroundStyle(Theme.ink)
                    Text(T("\(grouped(e.count)) 个词", "\(grouped(e.count)) words") + (e.detail.isEmpty ? "" : " · " + e.detail))
                        .font(.caption)
                        .foregroundStyle(Theme.sub)
                        .monospacedDigit()
                }
                Spacer()
                if loading == e.id {
                    ProgressView()
                } else if have {
                    Text(T("在书架上", "On the shelf")).font(.caption).foregroundStyle(Theme.sub)
                } else {
                    Image(systemName: "arrow.down.circle").foregroundStyle(Theme.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(have || loading != nil)
    }

    private func load() async {
        error = nil
        do { catalog = try await BookShop.catalog() } catch is CancellationError {} catch { self.error = error.localizedDescription }
    }
}
