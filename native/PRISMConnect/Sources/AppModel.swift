import Foundation
import Combine

@MainActor final class AppModel: ObservableObject {
    @Published var session: Session?
    @Published var isRestoring = true
    @Published var alerts: [AlertItem] = []
    @Published var patients: [Patient] = []
    @Published var isLoading = false
    @Published var error: String?
    private let api = SupabaseClient.shared

    func restore() async {
        guard isRestoring else { return }
        session = try? await api.restore(); isRestoring = false
        if session != nil { await refresh() }
    }
    func signIn(email: String, password: String) async {
        isLoading = true; error = nil
        do { session = try await api.signIn(email: email, password: password); await refresh() }
        catch { self.error = error.localizedDescription }
        isLoading = false
    }
    func refresh() async {
        guard let session else { return }
        isLoading = true; error = nil
        do { async let a = api.alerts(session: session); async let p = api.patients(session: session); (alerts, patients) = try await (a,p) }
        catch {
            self.error = error.localizedDescription
            if let apiError = error as? APIError, case .deactivated = apiError { await signOut() }
        }
        isLoading = false
    }
    func signOut() async { if let session { await api.signOut(session) }; session = nil; alerts = []; patients = [] }
}
