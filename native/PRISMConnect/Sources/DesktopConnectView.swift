import AVFoundation
import SwiftUI

private struct DesktopLoginChallenge: Decodable {
    let version: Int
    let requestId: String
    let secret: String
}

struct DesktopConnectView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase = .home
    @State private var challenge: DesktopLoginChallenge?
    @State private var organizationName = ""
    @State private var manualValue = ""
    @State private var error: String?
    @State private var isWorking = false

    private enum Phase {
        case home
        case scanning
        case manual
        case checking
        case confirm
        case approving
        case approved
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Label("Signed in as \(model.session?.user.email ?? "your PRISM account")", systemImage: "person.crop.circle")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .textSelection(.enabled)

                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.red)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }

                phaseContent
            }
            .padding(18)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Connect Desktop")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch phase {
        case .home:
            VStack(alignment: .leading, spacing: 16) {
                Text("Approve a desktop sign-in")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.foreground)
                Text("On the PRISM Desktop sign-in screen, choose PRISM Connect. Then scan the one-time QR code shown on that computer.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                primaryButton("Scan desktop QR code", icon: "qrcode.viewfinder", action: startScanning)
                secondaryButton("Enter QR contents manually", icon: "keyboard", action: { phase = .manual; error = nil })
            }

        case .scanning:
            VStack(alignment: .leading, spacing: 14) {
                Text("Point the camera at the QR code on your PRISM Desktop sign-in screen.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                QRScannerView(onCode: inspectChallenge, onFailure: cameraFailed)
                    .frame(height: 270)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                secondaryButton("Cancel scanning", icon: "xmark", action: reset)
            }

        case .manual:
            VStack(alignment: .leading, spacing: 14) {
                Text("Paste the contents of the Desktop QR code here.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                TextEditor(text: $manualValue)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .frame(minHeight: 130)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel("PRISM Desktop QR contents")
                primaryButton("Check sign-in request", icon: "checkmark.shield", action: { inspectChallenge(manualValue) }, disabled: manualValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                secondaryButton("Use camera", icon: "camera", action: startScanning)
            }

        case .checking:
            ProgressView("Checking the sign-in request…")
                .tint(Theme.blue)
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .confirm:
            if let challenge {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("SIGN-IN REQUEST")
                            .font(.caption2.weight(.bold))
                            .tracking(1.2)
                            .foregroundStyle(Theme.blue)
                        Text(organizationName)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Theme.foreground)
                        Text("This will sign in PRISM Desktop for this organisation as \(model.session?.user.email ?? "your account").")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.border))

                    Text("Only approve this if you started the request on your own PRISM Desktop. The code expires after 90 seconds and can only be used once.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    primaryButton("Approve desktop sign-in", icon: "checkmark.shield.fill", action: approve)
                    secondaryButton("Cancel", icon: "xmark", action: reset)
                }
            }

        case .approving:
            ProgressView("Approving this sign-in…")
                .tint(Theme.blue)
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .approved:
            VStack(alignment: .leading, spacing: 16) {
                Label("Sign-in approved", systemImage: "checkmark.circle.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.green)
                Text("PRISM Desktop is completing your sign-in. You can return to alerts.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                primaryButton("Return to PRISM Connect", icon: "arrow.left", action: { dismiss() })
            }
        }
    }

    private func startScanning() {
        error = nil
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            phase = .scanning
        case .notDetermined:
            Task {
                let allowed = await AVCaptureDevice.requestAccess(for: .video)
                if allowed {
                    phase = .scanning
                } else {
                    error = "Camera access was blocked. Allow camera access in Settings or enter the QR contents manually."
                    phase = .manual
                }
            }
        case .denied, .restricted:
            error = "Camera access is unavailable. Allow camera access in Settings or enter the QR contents manually."
            phase = .manual
        @unknown default:
            error = "Unable to check camera access. Enter the QR contents manually instead."
            phase = .manual
        }
    }

    @MainActor
    private func inspectChallenge(_ rawValue: String) {
        guard !isWorking else { return }
        isWorking = true
        error = nil
        phase = .checking

        Task {
            defer { isWorking = false }
            do {
                let decoded = try JSONDecoder().decode(DesktopLoginChallenge.self, from: Data(rawValue.utf8))
                let validSecret = decoded.secret.count == 64 && decoded.secret.allSatisfy(\.isHexDigit)
                guard decoded.version == 1, UUID(uuidString: decoded.requestId) != nil, validSecret else {
                    throw APIError.message("That QR code is not a valid PRISM Connect request.")
                }
                let name = try await model.previewDesktopLogin(requestID: decoded.requestId, secret: decoded.secret)
                challenge = decoded
                organizationName = name
                manualValue = ""
                phase = .confirm
            } catch {
                self.error = error.localizedDescription
                phase = .home
            }
        }
    }

    @MainActor
    private func approve() {
        guard let challenge, !isWorking else { return }
        isWorking = true
        error = nil
        phase = .approving
        Task {
            defer { isWorking = false }
            do {
                try await model.approveDesktopLogin(requestID: challenge.requestId, secret: challenge.secret)
                phase = .approved
            } catch {
                self.error = error.localizedDescription
                phase = .home
            }
        }
    }

    private func cameraFailed(_ message: String) {
        error = message
        phase = .manual
    }

    private func reset() {
        challenge = nil
        organizationName = ""
        manualValue = ""
        error = nil
        phase = .home
    }

    private func primaryButton(_ title: String, icon: String, action: @escaping () -> Void, disabled: Bool = false) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.blue)
        .disabled(disabled || isWorking)
    }

    private func secondaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .frame(minHeight: 46)
        }
        .buttonStyle(.bordered)
        .tint(Theme.foreground)
        .disabled(isWorking)
    }
}
