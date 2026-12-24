import Foundation
import Combine
import LocalAuthentication

@MainActor final class AppModel: ObservableObject {
    @Published var session: Session?
    @Published var isRestoring = true
    @Published var isUnlocked = false
    @Published var lockError: String?
    @Published var alerts: [AlertItem] = []
    @Published var patients: [Patient] = []
    @Published var isLoading = false
    @Published var error: String?
    @Published var lastUpdatedAt: Date?
    private let api = SupabaseClient.shared
    private var isRefreshing = false
    private var isUnlocking = false

    func clearError() { error = nil }

    func previewDesktopLogin(requestID: String, secret: String) async throws -> String {
        guard let session else { throw APIError.message("Sign in to PRISM Connect before approving a desktop sign-in.") }
        return try await api.previewDesktopLogin(requestID: requestID, secret: secret, session: session)
    }

    func approveDesktopLogin(requestID: String, secret: String) async throws {
        guard let session else { throw APIError.message("Sign in to PRISM Connect before approving a desktop sign-in.") }
        try await api.approveDesktopLogin(requestID: requestID, secret: secret, session: session)
    }

    func scans(patientID: String) async throws -> [ClinicalDocument] {
        guard let session else { throw APIError.message("Sign in to view this patient's scans.") }
        return try await api.scans(session: session, patientID: patientID)
    }

    func downloadScan(_ document: ClinicalDocument) async throws -> URL {
        guard let session, let filePath = document.file_path, !filePath.isEmpty else {
            throw APIError.message("This record has no scan file attached.")
        }
        let signedURL = try await api.signedScanURL(session: session, filePath: filePath)
        let (downloadURL, response) = try await URLSession.shared.download(from: signedURL)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.message("The scan download failed. Refresh the scan list and try again.")
        }
        let extensionName = URL(fileURLWithPath: document.file_name ?? "scan").pathExtension
        let localName = UUID().uuidString + (extensionName.isEmpty ? "" : ".\(extensionName)")
        let localURL = FileManager.default.temporaryDirectory.appendingPathComponent(localName)
        try FileManager.default.moveItem(at: downloadURL, to: localURL)
        return localURL
    }

    func restore() async {
        guard isRestoring else { return }
        session = try? await api.restore(); isRestoring = false
        isUnlocked = false
    }

    func unlock() async -> Bool {
        guard session != nil else { return false }
        guard !isUnlocked, !isUnlocking else { return isUnlocked }
        isUnlocking = true
        lockError = nil
        defer { isUnlocking = false }

        let context = LAContext()
        var canEvaluateError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &canEvaluateError) else {
            lockError = "Set a passcode on this iPhone to protect PRISM Connect."
            return false
        }
        do {
            let authenticated = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Unlock PRISM Connect to view patient information."
            )
            guard authenticated else { return false }
            isUnlocked = true
            await refresh()
            return true
        } catch {
            lockError = "Authentication was not completed. Try Face ID, Touch ID, or your iPhone passcode again."
            return false
        }
    }

    func lock() {
        guard session != nil else { return }
        isUnlocked = false
        lockError = nil
    }
    func signIn(email: String, password: String) async {
        isLoading = true; error = nil
        do { session = try await api.signIn(email: email, password: password); isUnlocked = true; await refresh() }
        catch { self.error = error.localizedDescription }
        isLoading = false
    }
    func refresh() async {
        guard let session, !isRefreshing else { return }
        isRefreshing = true
        isLoading = true; error = nil
        defer {
            isRefreshing = false
            isLoading = false
        }
        do {
            async let a = api.alerts(session: session)
            async let p = api.patients(session: session)
            let (newAlerts, newPatients) = try await (a, p)
            guard self.session?.user.id == session.user.id else { return }
            alerts = newAlerts
            patients = newPatients
            lastUpdatedAt = Date()
        }
        catch {
            guard self.session?.user.id == session.user.id else { return }
            let message = error.localizedDescription
            self.error = message
            if let apiError = error as? APIError, case .deactivated = apiError {
                await signOut(message: message)
            }
        }
    }
    func signOut(message: String? = nil) async {
        if let session { await api.signOut(session) }
        session = nil
        isUnlocked = false
        lockError = nil
        alerts = []
        patients = []
        lastUpdatedAt = nil
        error = message
    }
}
