import SwiftUI

@main
struct HappyTimeApp: App {
    @StateObject private var model = TimerModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            HomeScreen(model: model)
                .preferredColorScheme(.light)
                .tint(Palette.ink)
                .environment(\.locale, Locale(identifier: "zh_Hans_CN"))
                .onChange(of: phase, initial: true) { _, newPhase in
                    if newPhase == .active { model.restore() }
                    if newPhase == .background { model.panel = nil }
                }
        }
    }
}
