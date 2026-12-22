import SwiftUI
import UIKit

/// A full backup: the shelf plus each book's word list, sifting, progress, hard words, study log and settings
struct BackupFile: Codable, Identifiable {
    var app = "shuabaibian"
    var v = 1
    var at: Double                      // when it was made (seconds since 1970)
    var shelf: Shelf
    var books: [String: AppData]
    var dev: String? = nil              // id of the device that wrote it, used for sync
    var device: String? = nil           // iPhone / Mac, for display

    var id: Double { at }
    /// How many words have a record (studied + crossed off)
    var studied: Int { books.values.reduce(0) { $0 + $1.prog.count } }
    var when: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: Lang.en ? "en_US" : "zh_Hans_CN")
        f.setLocalizedDateFormatFromTemplate("MMMd HH:mm")
        return f.string(from: Date(timeIntervalSince1970: at))
    }
}

/// Automatic backup: writes to a folder the user picks (iCloud Drive recommended).
/// Deleting the app wipes the app's own data but not that folder, so it can be restored after reinstalling.
/// One file a day, overwritten during the day. Each install has its own id, so a freshly reinstalled empty app never overwrites older backups
final class BackupCenter: ObservableObject {
    static let shared = BackupCenter()

    /// Where backups go (for display); nil = turned off
    @Published private(set) var place: String?
    @Published private(set) var lastAt: Double
    @Published private(set) var error: String?
    @Published private(set) var busy = false
    /// Devices we have synced with: name and when it last wrote its file
    struct Peer: Identifiable {
        let name: String
        let at: Double
        var id: String { name }
    }
    @Published private(set) var peers: [Peer] = []

    private static let folderName = "BrushUp Backup"
    private static let prefix = "brushup-backup-"
    private static let syncPrefix = "brushup-sync-"
    private static let keep = 10

    private let ud = UserDefaults.standard
    private let io = DispatchQueue(label: "brushup.backup", qos: .utility)
    private var doneStamp = -1
    /// Files from other devices are read on their own queue: iCloud may have to download them, which must not block writing backups
    private let net = DispatchQueue(label: "brushup.sync", qos: .utility)
    private var pulling = false
    private var pulled: [String: Date] = [:]

    private init() {
        place = ud.data(forKey: "backupFolder") == nil ? nil : (ud.string(forKey: "backupPlace") ?? "")
        lastAt = ud.double(forKey: "backupAt")
        error = ud.string(forKey: "backupError")
    }

    enum Failure: LocalizedError {
        case noAccess, notOurs
        var errorDescription: String? {
            switch self {
            case .noAccess: return T("打不开备份文件夹，请重新选一次。", "Can't open the backup folder. Please choose it again.")
            case .notOurs: return T("这不是刷百遍的备份文件。", "This isn't a BrushUp backup file.")
            }
        }
    }

    /// Turned on, but no successful backup for 3 days or more
    var overdue: Bool {
        place != nil && error != nil && Date().timeIntervalSince1970 - lastAt > 3 * 86400
    }

    var lastText: String { text(lastAt) }

    func text(_ at: Double) -> String {
        guard at > 0 else { return T("还没有", "Not yet") }
        let f = DateFormatter()
        f.locale = Locale(identifier: Lang.en ? "en_US" : "zh_Hans_CN")
        f.setLocalizedDateFormatFromTemplate("MMMd HH:mm")
        return f.string(from: Date(timeIntervalSince1970: at))
    }

    // MARK: Backup

    /// Called when going to the background or finishing a session; writes nothing if the data hasn't changed
    func run(_ store: Store, force: Bool = false) {
        guard let bm = ud.data(forKey: "backupFolder"), !busy else { return }
        let stamp = store.changeStamp
        guard force || stamp != doneStamp else { return }
        busy = true
        let shelf = store.shelf, data = store.snapshot(), tag = installTag
        // The system suspends the app soon after it goes to the background, so ask for time to finish this write
        var task = UIBackgroundTaskIdentifier.invalid
        task = UIApplication.shared.beginBackgroundTask(withName: "backup") {
            UIApplication.shared.endBackgroundTask(task)
            task = .invalid
        }
        io.async {
            let r = Result { () -> Double in
                var b = BackupCenter.make(shelf, data)
                b.dev = tag
                b.device = MAC ? "Mac" : "iPhone"
                let raw = try JSONEncoder().encode(b)
                try BackupCenter.inFolder(bm) { dir in
                    // The copy other devices read, overwritten every time
                    try BackupCenter.write(raw, to: dir.appendingPathComponent(BackupCenter.syncPrefix + tag + ".json"))
                    // Only the phone writes the daily backups: the Mac has the same data, a second copy is useless and would confuse restoring
                    guard !MAC else { return }
                    try BackupCenter.write(raw, to: dir.appendingPathComponent(BackupCenter.fileName(tag)))
                    BackupCenter.prune(dir, tag)
                }
                return b.at
            }
            DispatchQueue.main.async {
                self.busy = false
                switch r {
                case .success(let at):
                    self.doneStamp = stamp
                    self.lastAt = at
                    self.error = nil
                    self.ud.set(at, forKey: "backupAt")
                    self.ud.removeObject(forKey: "backupError")
                case .failure(let e):
                    self.error = e.localizedDescription
                    self.ud.set(e.localizedDescription, forKey: "backupError")
                }
                if task != .invalid {
                    UIApplication.shared.endBackgroundTask(task)
                    task = .invalid
                }
            }
        }
    }

    /// Checks whether another device wrote something new and merges it. Not while a study page is open (ready returns false); tries again later
    func pull(_ store: Store, ready: @escaping () -> Bool, merged: @escaping (MergeResult) -> Void) {
        guard let bm = ud.data(forKey: "backupFolder"), !pulling, ready() else { return }
        pulling = true
        let tag = installTag, old = pulled
        net.async {
            let got = (try? BackupCenter.inFolder(bm) { dir -> [(String, Date, BackupFile)] in
                BackupCenter.names(dir, BackupCenter.syncPrefix).filter { $0 != BackupCenter.syncPrefix + tag + ".json" }.compactMap { n in
                    let url = dir.appendingPathComponent(n)
                    try? FileManager.default.startDownloadingUbiquitousItem(at: url)
                    let at = (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? Date()
                    if let o = old[n], o == at { return nil }
                    guard let f = try? BackupCenter.load(url), f.dev != nil, f.dev != tag else { return nil }
                    return (n, at, f)
                }
            }) ?? []
            DispatchQueue.main.async {
                self.pulling = false
                guard !got.isEmpty, ready() else { return }
                let r = store.mergeIn(got.map { $0.2 }.sorted { $0.at < $1.at })
                for (n, at, f) in got {
                    self.pulled[n] = at
                    let name = f.device ?? "?"
                    self.peers.removeAll { $0.name == name }
                    self.peers.append(Peer(name: name, at: f.at))
                }
                merged(r)
            }
        }
    }

    /// On the Mac, look in iCloud Drive for the backup folder the phone created, so it needn't be picked by hand
    func findOnMac(_ store: Store, done: @escaping (Bool) -> Void) {
        guard MAC, place == nil else { return done(place != nil) }
        net.async {
            let root = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
            var hit: URL? = nil
            if let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsPackageDescendants]) {
                for case let u as URL in e {
                    if e.level > 3 { e.skipDescendants(); continue }
                    if u.lastPathComponent == BackupCenter.folderName { hit = u; break }
                }
            }
            let bm = hit.flatMap { try? $0.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) }
            DispatchQueue.main.async {
                guard let bm = bm else { return done(false) }
                self.ud.set(bm, forKey: "backupFolder")
                self.ud.set("iCloud 云盘", forKey: "backupPlace")
                self.place = "iCloud 云盘"
                done(true)
            }
        }
    }

    /// After restoring, keep using the device id from that backup, so our own old sync file isn't taken for another device and counted twice
    func adopt(_ b: BackupFile) {
        guard !MAC, let d = b.dev else { return }
        ud.set(d, forKey: "backupTag")
        pulled = [:]
    }

    /// Folder picked. If it holds a backup with more progress than we have (usually after reinstalling), hand it to found to ask about restoring; otherwise back up right away
    func choose(_ url: URL, store: Store, found: @escaping (BackupFile) -> Void, failed: @escaping (String) -> Void) {
        guard !busy else { return }
        busy = true
        let shelf = store.shelf, data = store.snapshot()
        io.async {
            let r = Result { () -> (Data, BackupFile?) in
                guard url.startAccessingSecurityScopedResource() || MAC else { throw Failure.noAccess }
                defer { url.stopAccessingSecurityScopedResource() }
                let bm = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
                let best = try BackupCenter.inFolder(bm) { BackupCenter.best($0) }
                guard !MAC, let b = best, b.studied > BackupCenter.make(shelf, data).studied else { return (bm, nil) }
                return (bm, b)
            }
            DispatchQueue.main.async {
                self.busy = false
                switch r {
                case .success(let (bm, b)):
                    let where_ = (url.path.contains("CloudDocs") ? T("iCloud 云盘", "iCloud Drive") : (MAC ? T("这台 Mac", "This Mac") : T("这台 iPhone", "This iPhone")))
                    self.ud.set(bm, forKey: "backupFolder")
                    self.ud.set(where_, forKey: "backupPlace")
                    self.place = where_
                    if let b = b { found(b) } else { self.run(store, force: true) }
                case .failure(let e):
                    failed(e.localizedDescription)
                }
            }
        }
    }

    func turnOff() {
        for k in ["backupFolder", "backupPlace", "backupError"] { ud.removeObject(forKey: k) }
        place = nil
        error = nil
    }

    /// Reads a backup file (downloading it from iCloud first if needed)
    func read(_ url: URL, done: @escaping (Result<BackupFile, Error>) -> Void) {
        io.async {
            let ok = url.startAccessingSecurityScopedResource()
            let r = Result { try BackupCenter.load(url) }
            if ok { url.stopAccessingSecurityScopedResource() }
            DispatchQueue.main.async { done(r) }
        }
    }

    // MARK: Files

    /// Id of this install, part of the file name
    private var installTag: String {
        if let t = ud.string(forKey: "backupTag") { return t }
        let t = String(UUID().uuidString.prefix(4)).lowercased()
        ud.set(t, forKey: "backupTag")
        return t
    }

    private static func fileName(_ tag: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return prefix + f.string(from: Date()) + "-" + tag + ".json"
    }

    private static func make(_ shelf: Shelf, _ active: AppData) -> BackupFile {
        var books: [String: AppData] = [:]
        for b in shelf.books {
            if let d = b.id == shelf.active ? active : Store.loadBook(b.id) { books[b.id] = d }
        }
        return BackupFile(at: Date().timeIntervalSince1970, shelf: shelf, books: books)
    }

    private static func inFolder<V>(_ bm: Data, _ body: (URL) throws -> V) throws -> V {
        var stale = false
        let root = try URL(resolvingBookmarkData: bm, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
        guard root.startAccessingSecurityScopedResource() || MAC else { throw Failure.noAccess }
        defer { root.stopAccessingSecurityScopedResource() }
        if stale, let fresh = try? root.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(fresh, forKey: "backupFolder")
        }
        // If the picked folder isn't the backup folder itself, create one inside so files don't scatter
        let dir = root.lastPathComponent == folderName ? root : root.appendingPathComponent(folderName, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return try body(dir)
    }

    private static func write(_ raw: Data, to url: URL) throws {
        var outer: NSError?
        var inner: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &outer) { u in
            do { try raw.write(to: u, options: .atomic) } catch { inner = error }
        }
        if let e = inner ?? outer { throw e }
    }

    private static func load(_ url: URL) throws -> BackupFile {
        var outer: NSError?
        var got: Result<Data, Error> = .failure(Failure.noAccess)
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &outer) { u in
            got = Result { try Data(contentsOf: u) }
        }
        if let e = outer { throw e }
        let raw = try got.get()
        guard let b = try? JSONDecoder().decode(BackupFile.self, from: raw),
              b.app == "shuabaibian", !b.books.isEmpty else { throw Failure.notOurs }
        return b
    }

    /// Backup file names in the folder, newest first. Files not yet downloaded from iCloud are named ".original-name.icloud"
    private static func names(_ dir: URL, _ prefix: String = BackupCenter.prefix) -> [String] {
        let all = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        return all.map { n in
            n.hasPrefix(".") && n.hasSuffix(".icloud") ? String(n.dropFirst().dropLast(7)) : n
        }
        .filter { $0.hasPrefix(prefix) && $0.hasSuffix(".json") }
        .sorted(by: >)
    }

    /// The backup from the latest day; if that day has several (after a reinstall), the one with the most progress
    private static func best(_ dir: URL) -> BackupFile? {
        let ns = names(dir)
        guard let first = ns.first else { return nil }
        let day = first.prefix(prefix.count + 10)
        return ns.filter { $0.hasPrefix(day) }
            .compactMap { try? load(dir.appendingPathComponent($0)) }
            .max { $0.studied < $1.studied }
    }

    /// Only cleans up old files written by this install; files from earlier installs are never touched
    private static func prune(_ dir: URL, _ tag: String) {
        for n in names(dir).filter({ $0.hasSuffix("-\(tag).json") }).dropFirst(keep) {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(n))
        }
    }
}

/// The Backup section on the settings page
struct BackupSection: View {
    @ObservedObject private var center = BackupCenter.shared
    let store: Store
    let onFolder: () -> Void
    let onFile: () -> Void

    var body: some View {
        Section {
            if let place = center.place {
                LabeledContent(T("自动备份", "Automatic backup")) { Text(T("已打开 · \(place)", "On · \(place)")).foregroundStyle(Theme.sub) }
                LabeledContent(T("上次备份", "Last backup")) { Text(center.lastText).foregroundStyle(Theme.sub).monospacedDigit() }
                ForEach(center.peers) { p in
                    LabeledContent(T("和 \(p.name) 同步", "Synced with \(p.name)")) {
                        Text(center.text(p.at)).foregroundStyle(Theme.sub).monospacedDigit()
                    }
                }
                if let e = center.error {
                    Text(T("上次没成功：\(e)", "The last try failed: \(e)"))
                        .font(.footnote)
                        .foregroundStyle(Theme.red)
                }
                Button { center.run(store, force: true) } label: { working(T("现在备份一次", "Back up now")) }
                    .disabled(center.busy)
                Button(T("换个文件夹", "Change folder"), action: onFolder).disabled(center.busy)
                Button(T("关闭自动备份", "Turn off automatic backup")) { center.turnOff() }.disabled(center.busy)
            } else {
                Button(action: onFolder) { working(T("打开自动备份", "Turn on automatic backup")) }
                    .disabled(center.busy)
            }
            // No restoring on the Mac: it simply syncs with the phone
            if !MAC { Button(T("从备份恢复", "Restore from a backup"), action: onFile).disabled(center.busy) }
        } footer: {
            Text(MAC
                 ? T("和手机用同一个「BrushUp Backup」文件夹：两边背的会自动合并，一般几秒到几分钟对上。Mac 和手机要登录同一个 Apple 账户，并且都开着 iCloud 云盘。",
                     "Uses the same BrushUp Backup folder as your phone. What you study on each is merged automatically, usually within seconds to minutes. Both need the same Apple Account with iCloud Drive on.")
                 : center.place == nil
                 ? T("打开时选「iCloud 云盘」里的任意位置，会自动建一个「BrushUp Backup」文件夹。之后每次背完、离开 App 都会自动备份。不小心删了 App，重装后再选一次同一个位置，就能恢复。",
                     "Choose anywhere in iCloud Drive; a BrushUp Backup folder is created there. After that the app backs up whenever you finish a round or leave it. If you delete the app by accident, reinstall it and choose the same place to restore.")
                 : T("所有词书、进度、难词本、学习记录都在备份里，保留最近 10 天。不小心删了 App：重装后点「打开自动备份」，选回同一个位置，会问你要不要恢复。",
                     "Backups hold every word book, your progress, hard words and study log, for the last 10 days of use. If you delete the app: reinstall it, turn on automatic backup, choose the same place, and you'll be asked whether to restore.")).foregroundStyle(Theme.sub)
        }
    }

    private func working(_ t: String) -> some View {
        HStack {
            Text(t)
            Spacer()
            if center.busy { ProgressView() }
        }
    }
}

/// Reminder on the home page: only shown when automatic backup has failed for several days
struct BackupWarning: View {
    @ObservedObject private var center = BackupCenter.shared
    @EnvironmentObject var nav: Nav

    var body: some View {
        if center.overdue {
            Button { nav.tab = 3 } label: {
                Label(T("自动备份好几天没成功了，点这里去看看", "Automatic backup has been failing for days. Tap to check."), systemImage: "exclamationmark.triangle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.red)
                    .padding(.bottom, 14)
            }
            .buttonStyle(.plain)
        }
    }
}
