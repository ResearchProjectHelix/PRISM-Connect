import Foundation
import Security

struct Session: Codable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: TimeInterval
    var user: User
    enum CodingKeys: String, CodingKey { case accessToken = "access_token", refreshToken = "refresh_token", expiresAt = "expires_at", user }
}
struct User: Codable { var id: String; var email: String? }
struct Patient: Codable, Identifiable {
    var id: String; var name: String?; var mrn: String?; var hospital_id: String?; var family_history: String?
    var isShared: Bool? = nil
    var displayName: String { name ?? "Unknown patient" }
}
struct Profile: Codable { var organization_id: String?; var is_active: Bool? }
struct Blood: Codable { var patient_id: String; var test: String; var value: String }
struct Report: Codable { var patient_id: String; var type: String; var status: String }
struct Timeline: Codable { var patient_id: String; var label: String; var status: String }
struct AlertItem: Identifiable {
    var id: String; var patientID: String; var patientName: String; var mrn: String; var label: String; var high: Bool; var shared: Bool
}
struct ClinicalDocument: Decodable, Identifiable {
    let id: String
    let patient_id: String
    let name: String
    let category: String
    let type: String?
    let body_part: String?
    let clinician: String?
    let hospital: String?
    let doc_date: String?
    let notes: String?
    let file_name: String?
    let file_path: String?
    let uploaded_at: String?
}
struct AuthError: Codable { var message: String?; var error_description: String? }

enum APIError: LocalizedError {
    case configuration, profileUnavailable, message(String), deactivated
    var errorDescription: String? {
        switch self {
        case .configuration: return "This PRISM Connect build is missing its backend configuration. Contact your PRISM administrator."
        case .profileUnavailable: return "Your PRISM account profile could not be loaded. Please try again or contact your organisation administrator."
        case .message(let value): return value
        case .deactivated: return "Your account has been deactivated. Contact your organisation administrator."
        }
    }
}

final class SessionStore {
    private let key = "prism-connect-session"
    func load() -> Session? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Session.self, from: data)
    }
    func save(_ session: Session?) {
        let identity: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key]
        SecItemDelete(identity as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var item = identity; item[kSecValueData as String] = data; item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }
}
