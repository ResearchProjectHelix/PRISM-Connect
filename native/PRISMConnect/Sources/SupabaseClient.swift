import Foundation

final class SupabaseClient {
    static let shared = SupabaseClient()
    private let store = SessionStore()
    private var baseURL: URL? { URL(string: Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String ?? "") }
    private var anonKey: String { Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String ?? "" }
    private var decoder: JSONDecoder { JSONDecoder() }

    private func request(path: String, method: String = "GET", token: String? = nil, body: Data? = nil, query: [URLQueryItem] = []) async throws -> (Data, HTTPURLResponse) {
        guard let baseURL, !anonKey.isEmpty, !anonKey.contains("your-anon-key") else { throw APIError.configuration }
        guard var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else { throw APIError.configuration }
        components.queryItems = query.isEmpty ? nil : query
        guard let url = components.url else { throw APIError.configuration }
        var req = URLRequest(url: url); req.httpMethod = method; req.httpBody = body
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token ?? anonKey)", forHTTPHeaderField: "Authorization")
        if body != nil { req.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw APIError.message("The server returned an invalid response.") }
        return (data, http)
    }

    func signIn(email: String, password: String) async throws -> Session {
        let body = try JSONSerialization.data(withJSONObject: ["email": email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), "password": password])
        let (data, response) = try await request(path: "auth/v1/token", method: "POST", body: body, query: [URLQueryItem(name: "grant_type", value: "password")])
        guard (200..<300).contains(response.statusCode) else { throw APIError.message("Invalid credentials. Please try again.") }
        let session = try decoder.decode(Session.self, from: data); store.save(session); return session
    }
    func restore() async throws -> Session? {
        guard let saved = store.load() else { return nil }
        if saved.expiresAt > Date().timeIntervalSince1970 + 60 { return saved }
        let body = try JSONSerialization.data(withJSONObject: ["refresh_token": saved.refreshToken])
        do {
            let (data, response) = try await request(path: "auth/v1/token", method: "POST", body: body, query: [URLQueryItem(name: "grant_type", value: "refresh_token")])
            guard (200..<300).contains(response.statusCode) else { store.save(nil); return nil }
            let renewed = try decoder.decode(Session.self, from: data); store.save(renewed); return renewed
        } catch { store.save(nil); return nil }
    }
    func signOut(_ session: Session) async { _ = try? await request(path: "auth/v1/logout", method: "POST", token: session.accessToken); store.save(nil) }

    private func rows<T: Decodable>(_ type: T.Type, table: String, select: String, token: String, filters: [URLQueryItem] = [], order: String? = nil, limit: Int? = nil) async throws -> [T] {
        var query = [URLQueryItem(name: "select", value: select)] + filters
        if let order { query.append(URLQueryItem(name: "order", value: order)) }
        if let limit { query.append(URLQueryItem(name: "limit", value: String(limit))) }
        let (data, response) = try await request(path: "rest/v1/\(table)", token: token, query: query)
        guard (200..<300).contains(response.statusCode) else { throw APIError.message("Unable to load \(table). Check your connection and try again.") }
        return try decoder.decode([T].self, from: data)
    }
    func patients(session: Session) async throws -> [Patient] {
        let profile = try await rows(Profile.self, table: "user_profiles", select: "organization_id,is_active", token: session.accessToken, filters: [URLQueryItem(name: "id", value: "eq.\(session.user.id)")], limit: 1).first
        guard profile?.is_active != false else { throw APIError.deactivated }
        return try await rows(Patient.self, table: "patients", select: "id,name,mrn,hospital_id", token: session.accessToken, order: "name.asc,id.asc", limit: 1000)
    }
    func alerts(session: Session) async throws -> [AlertItem] {
        let profile = try await rows(Profile.self, table: "user_profiles", select: "organization_id,is_active", token: session.accessToken, filters: [URLQueryItem(name: "id", value: "eq.\(session.user.id)")], limit: 1).first
        guard profile?.is_active != false else { throw APIError.deactivated }
        let people = try await rows(Patient.self, table: "patients", select: "id,name,mrn,hospital_id,family_history", token: session.accessToken, order: "name.asc,id.asc", limit: 1000)
        guard !people.isEmpty else { return [] }
        let ids = people.map(\.id).joined(separator: ",")
        let filter = [URLQueryItem(name: "patient_id", value: "in.(\(ids))")]
        async let bloods = rows(Blood.self, table: "blood_tests", select: "patient_id,test,value", token: session.accessToken, filters: filter, limit: 5000)
        async let reports = rows(Report.self, table: "reports", select: "patient_id,type,status", token: session.accessToken, filters: filter, limit: 5000)
        async let timeline = rows(Timeline.self, table: "timeline_events", select: "patient_id,label,status", token: session.accessToken, filters: filter, limit: 5000)
        let (b, r, t) = try await (bloods, reports, timeline)
        let rules: [(String, String, Bool)] = [("GP Referral","GP Referral",false),("CT Scan","CT Scan",false),("MRI","MRI Scan",false),("Histopathology","Histopathology",true),("CA19-9","CA19-9",true),("MDT Review","MDT Review",true),("Family History","Family History",false)]
        var result: [AlertItem] = []
        for person in people {
            let pp = t.filter { $0.patient_id == person.id }; let pb = b.filter { $0.patient_id == person.id }; let pr = r.filter { $0.patient_id == person.id }
            for (key, label, high) in rules {
                let met: Bool
                switch key {
                case "Histopathology": met = pp.contains { $0.label == "Histopathology" && $0.status == "Completed" } || pr.contains { $0.type.contains("Pathology") && $0.status == "Available" }
                case "CA19-9": met = pb.contains { $0.test == "CA19-9" && $0.value != "Not recorded" }
                case "Family History": met = (person.family_history ?? "").isEmpty == false && person.family_history != "Not yet recorded"
                default: met = pp.contains { $0.label == label && $0.status == "Completed" }
                }
                if !met { result.append(AlertItem(id: "\(person.id):\(key)", patientID: person.id, patientName: person.displayName, mrn: person.mrn ?? "—", label: label, high: high, shared: profile?.organization_id != nil && person.hospital_id != nil && profile?.organization_id != person.hospital_id)) }
            }
        }
        return result.sorted { $0.high && !$1.high }
    }
}
