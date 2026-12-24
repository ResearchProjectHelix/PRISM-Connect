import SwiftUI

struct AppLockView: View {
    @EnvironmentObject private var model: AppModel
    @State private var isUnlocking = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.blue)
                    .accessibilityHidden(true)
                Text("PRISM Connect is locked")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.foreground)
                    .multilineTextAlignment(.center)
                Text("Unlock with Face ID or Touch ID. Your iPhone passcode is the fallback.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                if let lockError = model.lockError {
                    Text(lockError)
                        .font(.footnote)
                        .foregroundStyle(Theme.red)
                        .multilineTextAlignment(.center)
                }
                Button {
                    Task {
                        isUnlocking = true
                        _ = await model.unlock()
                        isUnlocking = false
                    }
                } label: {
                    HStack(spacing: 10) {
                        if isUnlocking { ProgressView().tint(.white) }
                        Text(isUnlocking ? "Checking…" : "Unlock PRISM Connect")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.blue)
                .disabled(isUnlocking)
                .padding(.top, 4)
            }
            .padding(28)
            .frame(maxWidth: 420)
        }
    }
}
