import SwiftUI
import Security

/// The key stays on this device: in the keychain, never in the saved progress, the backups or the sync files
enum KeyBox {
    private static let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                              kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "brushup") + ".lookup",
                                              kSecAttrAccount as String: "key"]
    /// A Mac build signed only to run locally has no keychain of its own; there it is a file that only this user can read
    private static var file: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent((Bundle.main.bundleIdentifier ?? "brushup") + ".lookup")
    }

    static func load() -> String {
        var q = base
        q[kSecReturnData as String] = true
        var r: AnyObject?
        if SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? Data, let s = String(data: d, encoding: .utf8) { return s }
        return MAC ? ((try? String(contentsOf: file, encoding: .utf8)) ?? "") : ""
    }

    @discardableResult static func save(_ key: String) -> Bool {
        SecItemDelete(base as CFDictionary)
        if MAC { try? FileManager.default.removeItem(at: file) }
        guard !key.isEmpty else { return true }
        var q = base
        q[kSecValueData as String] = Data(key.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        if SecItemAdd(q as CFDictionary, nil) == errSecSuccess { return true }
        guard MAC else { return false }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        return FileManager.default.createFile(atPath: file.path, contents: Data(key.utf8), attributes: [.posixPermissions: 0o600])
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
    private var store: Store? = nil
    private var key = ""
    private var queue: [String] = []
    private var running = 0
    private let ud = UserDefaults.standard

    var address: String { ud.string(forKey: "lookupAddress") ?? Explain.address }
    var model: String { ud.string(forKey: "lookupModel") ?? Explain.model }

    func attach(_ s: Store) {
        store = s
        key = KeyBox.load()
        ready = !key.isEmpty
    }

    /// An empty key keeps the one there is
    func set(key new: String, address a: String, model m: String) -> Bool {
        let k = new.trimmingCharacters(in: .whitespacesAndNewlines), a = a.trimmingCharacters(in: .whitespacesAndNewlines), m = m.trimmingCharacters(in: .whitespacesAndNewlines)
        ud.set(a.isEmpty ? nil : a, forKey: "lookupAddress")
        ud.set(m.isEmpty ? nil : m, forKey: "lookupModel")
        if !k.isEmpty {
            guard KeyBox.save(k) else { return false }
            key = k
            ready = true
        }
        return true
    }

    func forget() {
        KeyBox.save("")
        ud.removeObject(forKey: "lookupAllowed")
        key = ""
        ready = false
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
            return Explain.answer(d, status: (r as? HTTPURLResponse)?.statusCode ?? 0, word: word)
        } catch let e as URLError {
            return .failure(e.code == .timedOut ? .slow : [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(e.code) ? .offline : .other(e.localizedDescription))
        } catch {
            return .failure(.other(error.localizedDescription))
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

/// Settings: the service and its key
struct ExplainSettingsPage: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @ObservedObject private var ex = Explainer.shared
    @State private var key = ""
    @State private var address = ""
    @State private var model = ""
    @State private var trying = false
    @State private var result: (ok: Bool, text: String)? = nil

    var body: some View {
        SettingsPage(title: T("查词", "Word look-up")) {
            Section {
                SecureField(ex.ready ? T("已经存好，要换就重新填", "Saved. Type to replace it") : T("粘贴密钥，sk- 开头", "Paste the key, sk-…"), text: $key)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button { save() } label: {
                    HStack {
                        Text(trying ? T("正在试…", "Trying…") : T("保存并试一下", "Save and try")).fontWeight(.semibold)
                        Spacer()
                        if trying { ProgressView() }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(canSave ? Theme.hl : Theme.sub)
                .disabled(!canSave)
                if let r = result {
                    Text(r.text).font(.footnote).foregroundStyle(r.ok ? Theme.sub : Theme.red).fixedSize(horizontal: false, vertical: true)
                }
                if ex.ready {
                    Button(role: .destructive) {
                        ex.forget()
                        key = ""
                        result = nil
                    } label: {
                        Text(T("删掉密钥", "Remove the key")).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.red)
                }
            } header: {
                Text(T("密钥", "Key"))
            } footer: {
                Text(T("在 platform.deepseek.com 的「API keys」里创建。密钥只存在这台设备上，不进备份，也不同步，手机和 Mac 要各填一次。查词时只发出单词和词书上的意思，费用算在你自己的账户里。",
                       "Create one under API keys on platform.deepseek.com. It stays on this device: it isn't backed up or synced, so enter it on the phone and the Mac separately. Only the word and its meaning in the book are sent, and your own account is charged."))
                    .foregroundStyle(Theme.sub)
            }
            Section {
                Toggle(T("点书本就自动查", "Look up words when marked"), isOn: store.binding(\.settings.explain))
            } footer: {
                Text(T("背的时候点单词旁边的书本，几秒后详解就出现在卡片背面和词义本里。没网时标记的，下次打开再补查。", "Tap the book next to a word while studying. A few seconds later the explanation is on the back of the card and in the notebook. Words marked offline are looked up next time."))
                    .foregroundStyle(Theme.sub)
            }
            Section {
                field(T("地址", "Address"), Explain.address, $address)
                field(T("模型", "Model"), Explain.model, $model)
            } header: {
                Text(T("换别的服务", "Another service"))
            } footer: {
                Text(T("不用改。想换成格式相同的其他服务时再填，改完点「保存并试一下」。", "Leave these as they are, unless you use another service with the same format. Then press Save and try.")).foregroundStyle(Theme.sub)
            }
        }
        .onAppear {
            address = ex.address == Explain.address ? "" : ex.address
            model = ex.model == Explain.model ? "" : ex.model
        }
    }

    private var canSave: Bool { !trying && (ex.ready || !key.trimmingCharacters(in: .whitespaces).isEmpty) }

    private func field(_ name: String, _ hint: String, _ text: Binding<String>) -> some View {
        HStack {
            Text(name)
            TextField(hint, text: text)
                .multilineTextAlignment(.trailing)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
    }

    private func save() {
        guard ex.set(key: key, address: address, model: model) else {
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
                result = (true, T("可以用了。试查 acute：", "It works. For “acute”: ") + Explain.gist(t))
                ex.catchUp()
            case .failure(let e): result = (false, e.text)
            }
        }
    }
}
