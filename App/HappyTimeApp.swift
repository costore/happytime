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
                .onChange(of: phase, initial: true) { _, newPhase in
                    if newPhase == .active { model.restore() }
                }
                // A quick return can coalesce SwiftUI phase changes. Revoke
                // the open parent panel as soon as the scene backgrounds.
                .onReceive(NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification)) { _ in
                    model.panel = nil
                }
        }
    }
}
