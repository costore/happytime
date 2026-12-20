import Combine
import SwiftUI
import UIKit

@main
struct HappyTimeApp: App {
    @StateObject private var model = TimerModel()
    @AppStorage(AppLanguage.key, store: AppLanguage.preferences)
    private var language: AppLanguage = .chinese
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            HomeScreen(model: model, language: $language)
                .id(language)
                .preferredColorScheme(.light)
                .tint(Palette.ink)
                .environment(\.locale, language.locale)
                .onChange(of: language) { _, newLanguage in
                    model.reminder.update(for: model.record.session, language: newLanguage)
                }
                .onChange(of: phase, initial: true) { _, newPhase in
                    if newPhase == .active { model.restore() }
                }
                // Multiple sheets can host the visual banner. Announce it only once.
                .onReceive(model.reminder.$visible.removeDuplicates().dropFirst()) { visible in
                    guard visible else { return }
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                    UIAccessibility.post(notification: .announcement, argument: language.text("只有5分钟了。"))
                }
                // A quick return can coalesce SwiftUI phase changes. Revoke
                // the open parent panel as soon as the scene backgrounds.
                .onReceive(NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification)) { _ in
                    model.panel = nil
                    model.reminder.dismiss()
                }
        }
    }
}
