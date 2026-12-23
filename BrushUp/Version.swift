import SwiftUI
import UserNotifications

/// Before each install: raise MARKETING_VERSION in the project by one, set this date to today, and add a section at the top of CHANGELOG.md
enum AppVersion {
    static let date = "2026-12-23"
    static var number: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?" }
}

/// The small line at the bottom of the settings page. If phone and Mac show the same, they run the same version
struct VersionLine: View {
    var body: some View {
        Text(T("版本 \(AppVersion.number) · \(AppVersion.date)", "Version \(AppVersion.number) · \(AppVersion.date)"))
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(Theme.sub)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
            .accessibilityElement(children: .combine)
    }
}

/// An app installed from Xcode stops opening once its signature expires: after 7 days with a free Apple Account, a year with a paid one.
/// The date is in the provisioning profile inside the app; the Mac version and the simulator have none
enum Signature {
    static let ends: Date? = {
        guard !MAC, let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let raw = try? Data(contentsOf: url) else { return nil }
        return date(in: raw)
    }()

    /// The profile is a signed file with a property list in the middle
    static func date(in raw: Data) -> Date? {
        guard let a = raw.range(of: Data("<?xml".utf8)),
              let b = raw.range(of: Data("</plist>".utf8), in: a.lowerBound..<raw.endIndex),
              let p = try? PropertyListSerialization.propertyList(from: Data(raw[a.lowerBound..<b.upperBound]), format: nil) as? [String: Any] else { return nil }
        return p["ExpirationDate"] as? Date
    }

    static func text(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: Lang.en ? "en_US" : "zh_Hans_CN")
        f.setLocalizedDateFormatFromTemplate("MMMd HH:mm")
        return f.string(from: d)
    }

    /// A notification at 8 p.m. the day before
    static func remind() {
        let center = UNUserNotificationCenter.current(), id = "brushup-signature"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let end = ends, let eve = Calendar.current.date(byAdding: .day, value: -1, to: end),
              let fire = Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: eve), fire > Date() else { return }
        let c = UNMutableNotificationContent()
        c.title = T("刷百遍快到期了", "BrushUp is about to expire")
        c.body = T("\(text(end)) 之后会打不开。到时候连上 Mac，用 Xcode 再装一次，不要先删，进度还在。",
                   "It stops opening after \(text(end)). Connect to your Mac then and run it from Xcode again. Don't delete it first: your progress stays.")
        c.sound = .default
        let at = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        center.add(UNNotificationRequest(identifier: id, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: false)))
    }
}

/// Under the version: how long the phone app still opens. Shown for the last 30 days only, so a yearly signature doesn't get in the way
struct SignatureLine: View {
    var body: some View {
        if let end = Signature.ends, end.timeIntervalSinceNow < 30 * 86400 {
            let left = Int(end.timeIntervalSinceNow / 86400)
            Text(left > 0 ? T("能用到 \(Signature.text(end))，还有 \(left) 天", "Works until \(Signature.text(end)), \(left) \(left == 1 ? "day" : "days") left")
                          : T("\(Signature.text(end)) 之后要用 Xcode 再装一次", "Run it from Xcode again after \(Signature.text(end))"))
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(left > 1 ? Theme.sub : Theme.red)
                .frame(maxWidth: .infinity)
        }
    }
}
