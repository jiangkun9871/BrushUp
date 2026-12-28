import SwiftUI
import UserNotifications

/// Before each install: raise MARKETING_VERSION in the project by one, set this date to today, and add a section at the top of CHANGELOG.md
enum AppVersion {
    static let date = "2026-12-28"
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
