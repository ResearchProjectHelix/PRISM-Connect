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
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if model.isRestoring { ProgressView("Loading PRISM Connect…") }
            else if model.session == nil { SignInView() }
            else if model.isUnlocked { MainView() }
            else { AppLockView() }
        }
        .tint(Theme.blue)
        .task {
            await model.restore()
            if model.session != nil { _ = await model.unlock() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                model.lock()
            } else if phase == .active, model.session != nil, !model.isUnlocked {
                Task { _ = await model.unlock() }
            }
        }
    }
}

enum Theme {
    static let background = color(0x0F1115)
    static let card = color(0x161922)
    static let border = color(0x262B38)
    static let foreground = color(0xE8E9EC)
    static let muted = color(0x9AA0AD)
    static let blue = color(0x4A7FD6)
    static let red = color(0xCF5A5A)
    static let amber = color(0xC9903F)
    static let green = color(0x4A9C72)

    private static func color(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
