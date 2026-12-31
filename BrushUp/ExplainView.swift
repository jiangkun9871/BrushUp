import SwiftUI
import Security

/// The key is kept in the keychain, never in the saved progress, the backups or the sync files.
/// With syncing on it is in iCloud Keychain, end-to-end encrypted, and reaches the reader's other devices; otherwise it stays on this one
enum KeyBox {
    struct Saved: Equatable {
        var key = "", synced = false
        var service: [String]? = nil        // address and model. They travel with a synced key, so that it is not sent to another service
    }

    private static let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                              kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "brushup") + ".lookup",
                                              kSecAttrAccount as String: "key"]
    /// A Mac build signed only to run locally has no keychain of its own; there it is a file that only this user can read
    private static var file: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent((Bundle.main.bundleIdentifier ?? "brushup") + ".lookup")
    }

    private static func item(synced: Bool) -> [String: Any] {
        var q = base
        q[kSecAttrSynchronizable as String] = synced
        return q
    }

    private static func read(synced: Bool) -> (saved: Saved?, status: OSStatus) {
        var q = item(synced: synced)
        q[kSecReturnData as String] = true
        q[kSecReturnAttributes as String] = true
        var r: AnyObject?
        let st = SecItemCopyMatching(q as CFDictionary, &r)
        guard st == errSecSuccess, let d = r as? [String: Any], let v = d[kSecValueData as String] as? Data, let s = String(data: v, encoding: .utf8), !s.isEmpty else { return (nil, st) }
        let service = (d[kSecAttrComment as String] as? String)?.components(separatedBy: "\n")
        return (Saved(key: s, synced: synced, service: service?.count == 2 ? service : nil), st)
    }

    /// nil when the keychain can't be read just now, which is not the same as having no key
    static func load() -> Saved? {
        let a = read(synced: true)
        if let s = a.saved { return s }
        let b = read(synced: false)
        if let s = b.saved { return s }
        if let s = try? String(contentsOf: file, encoding: .utf8), !s.isEmpty { return Saved(key: s) }
        let none = [errSecSuccess, errSecItemNotFound, errSecMissingEntitlement]
        return none.contains(a.status) && none.contains(b.status) ? Saved() : nil
    }

    /// Writes the new one before the old one goes, so a failure loses nothing
    static func save(_ s: Saved) -> Bool {
        let q = item(synced: s.synced)
        var v: [String: Any] = [kSecValueData as String: Data(s.key.utf8),
                                kSecAttrAccessible as String: s.synced ? kSecAttrAccessibleAfterFirstUnlock : kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        v[kSecAttrComment as String] = (s.service ?? []).joined(separator: "\n")
        var st = SecItemUpdate(q as CFDictionary, v as CFDictionary)
        if st == errSecItemNotFound { st = SecItemAdd(q.merging(v) { $1 } as CFDictionary, nil) }
        if st == errSecSuccess {
            SecItemDelete(item(synced: !s.synced) as CFDictionary)
            try? FileManager.default.removeItem(at: file)
            return true
        }
        guard !s.synced else { return false }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: file)
        return FileManager.default.createFile(atPath: file.path, contents: Data(s.key.utf8), attributes: [.posixPermissions: 0o600])
    }

    /// A synced key goes from the other devices too
    static func remove() {
        SecItemDelete(item(synced: true) as CFDictionary)
        SecItemDelete(item(synced: false) as CFDictionary)
        try? FileManager.default.removeItem(at: file)
    }
}

/// Time to finish after the app has gone to the background
@MainActor private final class Hold {
    private var id = UIBackgroundTaskIdentifier.invalid
    func start() { id = UIApplication.shared.beginBackgroundTask(withName: "lookup") { [weak self] in Task { @MainActor in self?.end() } } }
    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

/// Looks marked words up, a few at a time, while the app goes on as usual
@MainActor final class Explainer: ObservableObject {
    static let shared = Explainer()
    @Published private(set) var busy: Set<String> = []          // waiting or on their way
    @Published private(set) var failed: [String: String] = [:]
    @Published private(set) var ready = false                   // a key has been entered
    @Published private(set) var synced = false                  // and is in iCloud Keychain
    private var store: Store? = nil
    private var key = ""
    private var queue: [String] = []
    private var running = 0
    private let ud = UserDefaults.standard

    var address: String { ud.string(forKey: "lookupAddress") ?? Explain.address }
    var model: String { ud.string(forKey: "lookupModel") ?? Explain.model }

    /// Shown in settings: DeepSeek, or the address of another service
    var serviceName: String { host == "api.deepseek.com" ? "DeepSeek" : host.isEmpty ? T("服务", "Service") : host }

    func attach(_ s: Store) {
        store = s
        refresh()
    }

    /// The key may have been entered, changed or removed on another device meanwhile
    func refresh() {
        guard let s = KeyBox.load() else { return }
        if s.key.isEmpty, ready { clear() }
        key = s.key
        if ready != !key.isEmpty { ready = !key.isEmpty }
        if synced != s.synced { synced = s.synced }
        if s.synced, let v = s.service { use(address: v[0], model: v[1]) }
    }

    private func use(address a: String, model m: String) {
        ud.set(a.isEmpty ? nil : a, forKey: "lookupAddress")
        ud.set(m.isEmpty ? nil : m, forKey: "lookupModel")
    }

    private func keep(_ k: String, synced on: Bool) -> Bool {
        guard KeyBox.save(.init(key: k, synced: on, service: [ud.string(forKey: "lookupAddress") ?? "", ud.string(forKey: "lookupModel") ?? ""])) else { return false }
        key = k
        ready = true
        synced = on
        return true
    }

    /// Off keeps it here and takes it from the other devices. A key saved before syncing existed stays here until this is turned on
    func sync(_ on: Bool) -> Bool { ready && (on == synced || keep(key, synced: on)) }

    /// An empty key keeps the one there is
    func set(key new: String, address a: String, model m: String) -> Bool {
        let k = new.trimmingCharacters(in: .whitespacesAndNewlines), a = a.trimmingCharacters(in: .whitespacesAndNewlines), m = m.trimmingCharacters(in: .whitespacesAndNewlines)
        use(address: a, model: m)
        // A first key is synced where the keychain allows it
        if !k.isEmpty { keepCredit(nil); noCredit = nil }        // it may be another account
        if !ready, !k.isEmpty { return keep(k, synced: true) || keep(k, synced: false) }
        return k.isEmpty && !synced || keep(k.isEmpty ? key : k, synced: synced)
    }

    func forget() {
        KeyBox.remove()
        clear()
    }

    private func clear() {
        ud.removeObject(forKey: "lookupAllowed")
        keepCredit(nil)
        noCredit = nil
        key = ""
        ready = false
        synced = false
        queue = []
        busy = []
        failed = [:]
    }

    // Nothing is sent to a service before the reader has agreed to that service. Another address asks again

    private var host: String { Explain.url(address)?.host?.lowercased() ?? "" }
    var allowed: Bool { !host.isEmpty && ud.string(forKey: "lookupAllowed") == host }
    private var waiting: [() -> Void] = []
    private var refused = ""        // not asked again by itself until the app is opened anew

    /// Runs `go` once the reader has agreed
    func ask(_ go: @escaping () -> Void, no: @escaping () -> Void = {}) {
        let h = host
        if allowed || h.isEmpty { go(); return }        // without an address nothing is sent, only an error is shown
        waiting.append(go)
        guard waiting.count == 1 else { return }
        // A menu that was just tapped has to close first
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            var top = (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.windows.first { $0.isKeyWindow }?.rootViewController
            while let up = top?.presentedViewController, !up.isBeingDismissed { top = up }
            guard let top = top else { self.waiting = []; no(); return }
            let a = UIAlertController(title: T("把单词发给 \(h)？", "Send words to \(h)?"),
                                      message: T("查词用的是你自己选的 AI 服务。每次只发出要查的单词和它在词书上的意思，还有你的密钥。学习进度不会发出。对方怎样处理，以它的隐私政策为准。",
                                                 "Look-ups use an AI service of your choice. Each one sends only the word, its meaning in the book and your key, never your progress. How the service handles them is set out in its own privacy policy."),
                                      preferredStyle: .alert)
            a.addAction(UIAlertAction(title: T("不发", "Don't send"), style: .cancel) { _ in
                self.refused = h
                self.waiting = []
                no()
            })
            a.addAction(UIAlertAction(title: T("同意", "Agree"), style: .default) { _ in
                self.ud.set(h, forKey: "lookupAllowed")
                let all = self.waiting
                self.waiting = []
                all.forEach { $0() }
            })
            top.present(a, animated: true)
        }
    }

    /// Just marked with the book
    func marked(_ k: String) {
        guard let s = store, s.data.settings.explain, ready, s.explained(k) == nil, allowed || refused != host else { return }
        look(k)
    }

    /// Whatever is still waiting: marked without a connection, or on the other device
    func catchUp() {
        guard let s = store, s.data.settings.explain, ready, allowed else { return }
        s.unexplained().forEach(look)
    }

    func look(_ k: String) {
        guard ready, !busy.contains(k) else { return }
        guard allowed || host.isEmpty else { ask { self.look(k) }; return }
        failed[k] = nil
        busy.insert(k)
        queue.append(k)
        next()
    }

    private func next() {
        while running < 3, !queue.isEmpty {
            let k = queue.removeFirst()
            guard let s = store, let it = s.byKey[k] else { busy.remove(k); continue }
            running += 1
            let book = s.shelf.active
            // Leaving the app right after marking a word should not lose it
            let hold = Hold()
            hold.start()
            Task {
                let r = await self.send(it.w, s.shownMeaning(it))
                self.running -= 1
                self.busy.remove(k)
                switch r {
                case .success(let t):
                    // Another book may have been opened meanwhile; its words are not these
                    if s.shelf.active == book {
                        s.setExplained(k, t)
                        if UIApplication.shared.applicationState == .background {
                            s.saveNow(wait: true)
                            BackupCenter.shared.run(s)
                        }
                    }
                case .failure(let e):
                    self.failed[k] = e.text
                    // The rest would run into the same thing; they are tried again later
                    self.queue.forEach { self.busy.remove($0) }
                    self.queue = []
                }
                self.next()
                hold.end()
            }
        }
    }

    func send(_ word: String, _ meaning: String) async -> Result<String, Explain.Trouble> {
        guard let url = Explain.url(address) else { return .failure(.address) }
        guard allowed else { return .failure(.other(T("还没有同意发送。", "Sending has not been allowed."))) }
        var q = URLRequest(url: url, timeoutInterval: 40)
        q.httpMethod = "POST"
        q.setValue("application/json", forHTTPHeaderField: "Content-Type")
        q.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        q.httpBody = Explain.body(word, meaning, model: model, address: address, english: Lang.en)
        do {
            let (d, r) = try await URLSession.shared.data(for: q)
            note(Explain.cost(d))
            return Explain.answer(d, status: (r as? HTTPURLResponse)?.statusCode ?? 0, word: word)
        } catch let e as URLError {
            return .failure(e.code == .timedOut ? .slow : [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(e.code) ? .offline : .other(e.localizedDescription))
        } catch {
            return .failure(.other(error.localizedDescription))
        }
    }

    // MARK: Credit

    /// What the account still holds, as last asked for
    @Published private(set) var credit: Explain.Credit? = UserDefaults.standard.data(forKey: "lookupCredit").flatMap { try? JSONDecoder().decode(Explain.Credit.self, from: $0) }
    @Published private(set) var asking = false
    @Published private(set) var noCredit: String? = nil
    var hasCredit: Bool { ready && Explain.creditURL(address) != nil }
    var looksLeft: Int? { credit.flatMap { Explain.looksLeft($0, spent: spent) } }
    /// Answers so far on this device and what they cost
    private var spent: [Int] { ud.array(forKey: "lookupSpent") as? [Int] ?? [0, 0, 0] }

    private func note(_ c: [Int]) {
        guard c[0] > 0 else { return }
        let s = spent
        ud.set([s[0] + 1, s[1] + c[0], s[2] + c[1]], forKey: "lookupSpent")
    }

    private func keepCredit(_ c: Explain.Credit?) {
        credit = c
        ud.set(c.flatMap { try? JSONEncoder().encode($0) }, forKey: "lookupCredit")
    }

    /// Asked only when the reader taps for it
    func askCredit() {
        guard !asking, ready, let url = Explain.creditURL(address) else { return }
        ask { [self] in
            asking = true
            noCredit = nil
            let mine = key
            var q = URLRequest(url: url, timeoutInterval: 20)
            q.setValue("Bearer " + mine, forHTTPHeaderField: "Authorization")
            Task {
                let r = try? await URLSession.shared.data(for: q)
                asking = false
                guard mine == key else { return }       // another key has been entered meanwhile
                let status = (r?.1 as? HTTPURLResponse)?.statusCode ?? 0
                if status == 200, let c = r.flatMap({ Explain.credit($0.0) }) { keepCredit(c) }
                else { noCredit = r == nil ? Explain.Trouble.offline.text : status == 401 ? T("API key 不对，请更换。", "The key was refused. Replace it.") : T("没查到余额，过一会儿再试。", "The balance couldn't be read. Try again later.") }
            }
        }
    }

    /// The word stands out wherever it comes up, in any of its forms
    nonisolated static func styled(_ text: String, _ word: String, size: CGFloat) -> AttributedString {
        var a = AttributedString(text)
        let base = word.trimmingCharacters(in: .whitespaces)
        // stretch → stretching, acute → acutely, confine → confining, modify → modified
        let stem = base.count > 4 && !base.contains(" ") && (base.hasSuffix("e") || base.hasSuffix("y")) ? String(base.dropLast()) : base
        // Short words only take real endings: rib → ribs, ribbing, but not ribbon
        let ends = stem != base ? "[eyi][a-z]{0,4}" : base.count > 4 ? "[a-z]{0,4}" : "(?:s|es|d|[a-z]?(?:ed|er|ing))?"
        guard !base.isEmpty, let re = try? NSRegularExpression(pattern: "(?<![A-Za-z])" + NSRegularExpression.escapedPattern(for: stem) + ends + "(?![A-Za-z])", options: .caseInsensitive) else { return a }
        for m in re.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let r = Range(m.range, in: text), let ar = Range(r, in: a) else { continue }
            a[ar].font = Theme.word(size)
            a[ar].foregroundColor = Theme.hl
        }
        return a
    }
}

/// The explanation as it is shown everywhere: on the answer page, in the notebook and right after it arrives
struct ExplainText: View {
    @EnvironmentObject var store: Store
    let k: String
    var size: CGFloat = 16
    var short = false       // just what the word means at heart

    var body: some View {
        if let t = store.explained(k) {
            let w = store.byKey[k]?.w ?? k
            if short {
                Text(Explainer.styled(Explain.gist(t), w, size: size + 1))
                    .font(Theme.zh(size))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(4)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(t.components(separatedBy: "\n").filter { !$0.isEmpty }.enumerated()), id: \.offset) { _, l in line(l, w) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func line(_ l: String, _ w: String) -> some View {
        let p = Explain.label(l)
        var head = AttributedString(p.head.isEmpty ? "" : p.head + "  ")
        head.foregroundColor = Theme.sub
        return Text(head + Explainer.styled(p.rest, w, size: size + 1))
            .font(Theme.zh(size))
            .foregroundStyle(Theme.ink)
            .lineSpacing(5)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The explanation, or how far looking it up has got
struct ExplainBlock: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var ex = Explainer.shared
    let k: String
    var size: CGFloat = 16
    var short = false

    /// Whether there is anything to show
    @MainActor static func has(_ k: String, _ store: Store) -> Bool {
        store.explained(k) != nil || Explainer.shared.busy.contains(k) || Explainer.shared.failed[k] != nil
    }

    var body: some View {
        if ex.busy.contains(k) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(T("正在查…", "Looking it up…")).font(.system(size: 14 * ZOOM)).foregroundStyle(Theme.sub)
            }
        } else {
            if let why = ex.failed[k] {
                HStack(spacing: 12) {
                    Text(why).font(.system(size: 14 * ZOOM)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
                    ExplainButton(title: T("再试一次", "Try again"), icon: "arrow.clockwise", k: k)
                }
            }
            ExplainText(k: k, size: size, short: short)
        }
    }
}

/// Look it up now, or again. Without k: all that are waiting
struct ExplainButton: View {
    @ObservedObject private var ex = Explainer.shared
    @EnvironmentObject var store: Store
    let title: String
    let icon: String
    var k: String? = nil

    var body: some View {
        if ex.ready {
            Button {
                if let k = k { ex.look(k) } else { store.unexplained().forEach(ex.look) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                    Text(title)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .overlay(Capsule().stroke(Theme.line, lineWidth: 1.5))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .fixedSize()
        }
    }
}

/// Above the notebook: how many words are still without an explanation
struct ExplainWaiting: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var ex = Explainer.shared

    var body: some View {
        let n = store.unexplained().count
        if n > 0 {
            HStack {
                Text(!ex.ready ? T("\(n) 个词还没有详解。在「设置 → 查词」填上密钥就能查。", "\(n) not explained yet. Add a key in Settings → Word look-up.")
                     : ex.busy.isEmpty ? T("\(n) 个词还没有详解", "\(n) not explained yet") : T("正在查，还剩 \(ex.busy.count) 个", "Looking up, \(ex.busy.count) left"))
                    .font(.footnote).foregroundStyle(Theme.sub).monospacedDigit()
                Spacer(minLength: 12)
                if ex.busy.isEmpty { ExplainButton(title: T("现在查", "Look up now"), icon: "text.magnifyingglass") }
            }
            .listRowBackground(Theme.paper)
            .listRowSeparator(.hidden)
        }
    }
}

/// The row on the settings page
struct ExplainMenu: View {
    @ObservedObject private var ex = Explainer.shared
    var body: some View {
        MenuRow(icon: "text.magnifyingglass", title: T("查词", "Word look-up"), value: ex.ready ? T("已设好", "Ready") : T("没填密钥", "No key")) { ExplainSettingsPage() }
    }
}

/// Settings → Word look-up: the service, what is left on the account, and when to look up. The key itself is one level down
struct ExplainSettingsPage: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @ObservedObject private var ex = Explainer.shared

    var body: some View {
        SettingsPage(title: T("查词", "Word look-up")) {
            Section {
                NavigationLink { ExplainKeyPage() } label: {
                    row("API key", ex.ready ? T("已设置", "Set") : T("未设置", "Not set"))
                }
                NavigationLink { ExplainServicePage() } label: {
                    row(T("服务和模型", "Service and model"), ex.address == Explain.address && ex.model == Explain.model ? T("默认", "Default") : ex.model)
                }
            } header: {
                Text(ex.serviceName)
            } footer: {
                Text(T("用你自己的 API key 查单词详解，费用由服务商按用量收取。", "Explanations are looked up with your own API key. The service charges your account by use.")).foregroundStyle(Theme.sub)
            }
            if ex.hasCredit {
                Section {
                    Button { ex.askCredit() } label: {
                        HStack(spacing: 10) {
                            row(T("余额", "Balance"), ex.asking ? T("正在查询…", "Checking…") : ex.credit?.text ?? T("点一下查询", "Tap to check"))
                            Image(systemName: "arrow.clockwise").font(.footnote.weight(.semibold)).foregroundStyle(Theme.hl).opacity(ex.asking ? 0.35 : 1).accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(ex.asking)
                    row(T("大约还能查", "Look-ups left"), left)
                } header: {
                    Text(T("用量", "Usage"))
                } footer: {
                    Text(ex.noCredit ?? T("按这台设备上查词的平均花费和余额估算，只是个大概。", "A rough estimate from the balance and what look-ups on this device have cost on average."))
                        .foregroundStyle(ex.noCredit == nil ? Theme.sub : Theme.red)
                }
            }
            Section {
                Toggle(T("点书本就自动查", "Look up words when marked"), isOn: store.binding(\.settings.explain))
            } header: {
                Text(T("什么时候查", "When to look up"))
            } footer: {
                Text(T("背的时候点单词旁边的书本，几秒后详解就出现在卡片背面和词义本里。没网时标记的，下次打开再补查。", "Tap the book next to a word while studying. A few seconds later the explanation is on the back of the card and in the notebook. Words marked offline are looked up next time."))
                    .foregroundStyle(Theme.sub)
            }
        }
    }

    private var left: String {
        guard let c = ex.credit else { return "—" }
        if c.total <= 0 { return T("余额不足", "No credit") }
        guard let n = ex.looksLeft else { return T("查过词后开始估算", "After the first look-up") }
        return n > 99_999 ? T("10 万个以上", "Over 100,000") : T("约 \(grouped(n)) 个词", "About \(grouped(n)) words")
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).foregroundStyle(Theme.ink)
            Spacer(minLength: 16)
            Text(value).foregroundStyle(Theme.sub).lineLimit(1).monospacedDigit()
        }
    }
}

/// Entering, checking and removing the key
struct ExplainKeyPage: View {
    @ObservedObject private var ex = Explainer.shared
    @State private var key = ""
    @State private var trying = false
    @State private var noSync = false
    @State private var removing = false
    @State private var result: (ok: Bool, text: String)? = nil

    var body: some View {
        SettingsPage(title: "API key") {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: ex.ready ? "checkmark.circle" : "key").font(.title3).foregroundStyle(ex.ready ? Theme.hl : Theme.sub).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ex.serviceName).fontWeight(.semibold).foregroundStyle(Theme.ink)
                            Text(ex.ready ? T("API key 已存在钥匙串里", "The key is in the keychain") : T("还没有设置 API key", "No key yet")).font(.footnote).foregroundStyle(Theme.sub)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    SecureField(ex.ready ? T("输入新的 API key 来替换", "Enter a new key to replace it") : T("粘贴 API key，sk- 开头", "Paste the key, sk-…"), text: $key)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    if let r = result {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: r.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill").foregroundStyle(r.ok ? Theme.hl : Theme.red).accessibilityHidden(true)
                            Text(r.text).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.footnote)
                    }
                    Button { save() } label: {
                        Text(trying ? T("正在验证…", "Checking…") : typed ? T("保存并验证", "Save and check") : T("验证连接", "Check the connection")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButton())
                    .opacity(can ? 1 : 0.45)
                    .disabled(!can)
                }
                .padding(.vertical, 8)
            } footer: {
                Text(T("密钥存在钥匙串里，不进备份和同步文件。验证时会试查一个单词，费用很少。", "The key is kept in the keychain, not in backups or sync files. Checking looks up one word, which costs very little."))
                    .foregroundStyle(Theme.sub)
            }
            if ex.ready {
                Section {
                    Toggle(T("用 iCloud 钥匙串同步密钥", "Sync the key with iCloud Keychain"), isOn: Binding(get: { ex.synced }, set: { on in
                        noSync = !ex.sync(on)
                    }))
                    if noSync {
                        Text(T("没改成。这台设备现在用不了 iCloud 钥匙串。", "That didn't work: iCloud Keychain can't be used on this device now.")).font(.footnote).foregroundStyle(Theme.red).fixedSize(horizontal: false, vertical: true)
                    }
                } footer: {
                    Text(T("打开后，手机和 Mac 填一次就行。两边要登录同一个 Apple 账户，并在系统设置的 iCloud 里打开「密码与钥匙串」。关掉后，密钥只留在这台设备上，其他设备上的会一起删掉。",
                           "Enter the key once for iPhone and Mac. Both need the same Apple Account, with Passwords & Keychain turned on under iCloud in the system settings. Turning this off keeps the key on this device only and removes it from the others."))
                        .foregroundStyle(Theme.sub)
                }
            }
            Section {
                if ex.address == Explain.address {
                    Link(destination: URL(string: "https://platform.deepseek.com/api_keys")!) {
                        HStack {
                            Text(T("去 DeepSeek 平台创建", "Create one at DeepSeek"))
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.sub)
                        }
                        .contentShape(Rectangle())
                    }
                    .foregroundStyle(Theme.hl)
                }
                if ex.ready {
                    Button(role: .destructive) { removing = true } label: {
                        Text(T("删除 API key", "Remove the key")).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.red)
                    .disabled(trying)
                }
            }
        }
        .confirmationDialog(T("删除 API key？", "Remove the key?"), isPresented: $removing, titleVisibility: .visible) {
            Button(T("删除", "Remove"), role: .destructive) {
                ex.forget()
                key = ""
                result = nil
            }
        } message: {
            Text(ex.synced ? T("会从你所有设备上删掉。已经查好的详解还在。", "It goes from all your devices. Explanations you already have stay.") : T("已经查好的详解还在。", "Explanations you already have stay."))
        }
    }

    private var typed: Bool { !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var can: Bool { !trying && (ex.ready || typed) }

    private func save() {
        let own = ex.address == Explain.address ? "" : ex.address, model = ex.model == Explain.model ? "" : ex.model
        guard ex.set(key: key, address: own, model: model) else {
            result = (false, T("密钥没存上，再试一次。", "The key couldn't be saved. Try again."))
            return
        }
        key = ""
        trying = true
        result = nil
        ex.ask({ test() }, no: {
            trying = false
            result = (false, T("密钥存好了。你没有同意发送，所以没有试。", "The key is saved. It wasn't tried, because you didn't agree to send."))
        })
    }

    private func test() {
        Task {
            let r = await ex.send("acute", T("adj. 急性的；敏锐的", "adj. severe; keen"))
            trying = false
            switch r {
            case .success(let t):
                result = (true, T("连接正常。试查 acute：", "It works. For “acute”: ") + Explain.gist(t))
                ex.catchUp()
            case .failure(let e): result = (false, e.text)
            }
        }
    }
}

/// Another service that speaks the same format
struct ExplainServicePage: View {
    @ObservedObject private var ex = Explainer.shared
    @State private var address = ""
    @State private var model = ""

    var body: some View {
        SettingsPage(title: T("服务和模型", "Service and model")) {
            Section {
                field(T("地址", "Address"), Explain.address, $address)
                field(T("模型", "Model"), Explain.model, $model)
            } footer: {
                Text(T("不用改，空着就是 DeepSeek。想换成格式相同的其他服务时再填，返回后在「API key」里换上那家的密钥并验证。",
                       "Leave these empty to use DeepSeek. For another service with the same format, fill them in, then go back and enter its key under API key.")).foregroundStyle(Theme.sub)
            }
        }
        .onAppear {
            address = ex.address == Explain.address ? "" : ex.address
            model = ex.model == Explain.model ? "" : ex.model
        }
        .onDisappear {
            let was = (ex.address == Explain.address ? "" : ex.address, ex.model == Explain.model ? "" : ex.model)
            if was != (address, model) { _ = ex.set(key: "", address: address, model: model) }
        }
    }

    private func field(_ name: String, _ hint: String, _ text: Binding<String>) -> some View {
        HStack {
            Text(name)
            TextField(hint, text: text)
                .multilineTextAlignment(.trailing)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
    }
}
