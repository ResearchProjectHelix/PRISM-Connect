import SwiftUI

@main
struct PRISMConnectApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        Group {
            if model.isRestoring { ProgressView("Loading PRISM Connect…") }
            else if model.session == nil { SignInView() }
            else { MainView() }
        }
        .tint(Theme.blue)
        .task { await model.restore() }
    }
}

enum Theme {
    static let background = Color(red: 0.035, green: 0.055, blue: 0.08)
    static let card = Color(red: 0.075, green: 0.10, blue: 0.14)
    static let blue = Color(red: 0.18, green: 0.47, blue: 0.95)
    static let muted = Color(red: 0.62, green: 0.68, blue: 0.75)
    static let red = Color(red: 0.95, green: 0.30, blue: 0.32)
    static let amber = Color(red: 0.96, green: 0.67, blue: 0.20)
}
