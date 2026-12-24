import SwiftUI

struct SignInView: View {
    @EnvironmentObject private var model: AppModel
    @FocusState private var focusedField: SignInField?
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false

    private enum SignInField: Hashable {
        case email
        case password
    }

    private var canSignIn: Bool {
        email.trimmingCharacters(in: .whitespacesAndNewlines).contains("@") && !password.isEmpty
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    brandHeader

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Welcome back")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Sign in with your PRISM account to view clinical alerts and patient records.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 8) {
                            fieldLabel("EMAIL")
                            TextField("clinician@hospital.ie", text: $email)
                                .textContentType(.username)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textFieldStyle(.plain)
                                .focused($focusedField, equals: .email)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .password }
                                .padding(.horizontal, 14)
                                .frame(height: 52)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
                                .accessibilityLabel("Email address")
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            fieldLabel("PASSWORD")
                            HStack(spacing: 10) {
                                Group {
                                    if showPassword {
                                        TextField("Password", text: $password)
                                    } else {
                                        SecureField("Password", text: $password)
                                    }
                                }
                                .textContentType(.password)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .focused($focusedField, equals: .password)
                                .submitLabel(.go)
                                .onSubmit(signIn)
                                .accessibilityLabel("Password")

                                Button(showPassword ? "Hide" : "Show") {
                                    showPassword.toggle()
                                    focusedField = .password
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.muted)
                                .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 52)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
                        }
                    }

                    if let error = model.error {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(Theme.red)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    }

                    Button(action: signIn) {
                        HStack(spacing: 10) {
                            if model.isLoading {
                                ProgressView().tint(.white)
                            }
                            Text(model.isLoading ? "Signing in…" : "Sign In")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.blue)
                    .disabled(model.isLoading || !canSignIn)

                    Text("Account access is managed by your organisation administrator.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 26)
                .padding(.top, 28)
                .padding(.bottom, 30)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onChange(of: email) { model.clearError() }
        .onChange(of: password) { model.clearError() }
    }

    private var brandHeader: some View {
        HStack(spacing: 16) {
            Image("PRISMLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.12)))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("PRISM")
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .tracking(2.2)
                    .foregroundStyle(.white)
                Text("CONNECT")
                    .font(.caption.weight(.bold))
                    .tracking(2.4)
                    .foregroundStyle(Theme.blue)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 12)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .tracking(1.2)
            .foregroundStyle(Theme.muted)
    }

    private func signIn() {
        focusedField = nil
        Task { await model.signIn(email: email, password: password) }
    }
}

struct MainView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { AlertsListView() }
                .tabItem { Label("Alerts", systemImage: "exclamationmark.bubble") }
                .tag(0)

            NavigationStack { PatientListView() }
                .tabItem { Label("Patients", systemImage: "person.2") }
                .tag(1)

            NavigationStack { SettingsView() }
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(2)
        }
        .task {
            if model.lastUpdatedAt == nil { await model.refresh() }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                guard !Task.isCancelled else { break }
                await model.refresh()
            }
        }
        .tint(Theme.blue)
    }
}

struct AlertsListView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List {
            if let updated = model.lastUpdatedAt {
                Label {
                    Text("Updated \(updated, style: .relative)")
                } icon: {
                    Image(systemName: "clock")
                }
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .listRowBackground(Theme.background)
            }

            if let error = model.error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(Theme.card)
            }

            if model.isLoading && model.alerts.isEmpty {
                ProgressView("Loading alerts…")
                    .listRowBackground(Theme.background)
            } else if model.alerts.isEmpty && model.error == nil {
                ContentUnavailableView(
                    "All caught up",
                    systemImage: "checkmark.circle.fill",
                    description: Text("There are no outstanding completeness items across your patients.")
                )
                .foregroundStyle(Theme.muted)
                .listRowBackground(Theme.background)
            }

            ForEach(model.alerts) { item in
                NavigationLink {
                    PatientDetailView(
                        patient: model.patients.first { $0.id == item.patientID }
                            ?? Patient(id: item.patientID, name: item.patientName, mrn: item.mrn, hospital_id: nil, family_history: nil)
                    )
                } label: {
                    AlertRow(item: item)
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Alerts")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    DesktopConnectView()
                } label: {
                    Image(systemName: "desktopcomputer")
                }
                .accessibilityLabel("Connect Desktop")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await model.refresh() }
                } label: {
                    if model.isLoading {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(model.isLoading)
                .accessibilityLabel("Refresh alerts")
            }
        }
        .refreshable { await model.refresh() }
    }
}

private struct AlertRow: View {
    let item: AlertItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(item.high ? Theme.red : Theme.amber)
                .frame(width: 9, height: 9)
                .padding(.top, 6)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.patientName)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text("MRN \(item.mrn)")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                Text("\(item.label) not completed")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)

                HStack(spacing: 8) {
                    Text(item.high ? "HIGH PRIORITY" : "STANDARD")
                        .font(.caption2.weight(.bold))
                        .tracking(0.5)
                        .foregroundStyle(item.high ? Theme.red : Theme.amber)
                    if item.shared {
                        Text("SHARED")
                            .font(.caption2.weight(.bold))
                            .tracking(0.5)
                            .foregroundStyle(Theme.blue)
                    }
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}

struct PatientListView: View {
    @EnvironmentObject private var model: AppModel
    @State private var search = ""

    private var filteredPatients: [Patient] {
        guard !search.isEmpty else { return model.patients }
        return model.patients.filter {
            $0.displayName.localizedCaseInsensitiveContains(search)
                || ($0.mrn ?? "").localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        List {
            if let error = model.error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.red)
                    .listRowBackground(Theme.card)
            }

            if model.isLoading && model.patients.isEmpty {
                ProgressView("Loading patients…")
                    .listRowBackground(Theme.background)
            } else if filteredPatients.isEmpty && model.error == nil {
                ContentUnavailableView.search(text: search)
                    .listRowBackground(Theme.background)
            }

            ForEach(filteredPatients) { patient in
                NavigationLink {
                    PatientDetailView(patient: patient)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(patient.displayName)
                            .fontWeight(.semibold)
                        Text("MRN \(patient.mrn ?? "Not recorded")")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                        if patient.isShared == true {
                            Label("Shared record", systemImage: "person.2.fill")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Theme.blue)
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Patients")
        .searchable(text: $search, prompt: "Name or MRN")
        .refreshable { await model.refresh() }
    }
}

struct PatientDetailView: View {
    @EnvironmentObject private var model: AppModel
    let patient: Patient

    private var patientAlerts: [AlertItem] {
        model.alerts.filter { $0.patientID == patient.id }
    }

    var body: some View {
        List {
            Section("Patient") {
                LabeledContent("Name", value: patient.displayName)
                LabeledContent("MRN", value: patient.mrn ?? "Not recorded")
                if patient.isShared == true || patientAlerts.contains(where: \.shared) {
                    Label("Shared from another organisation", systemImage: "person.2.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.blue)
                }
            }

            Section("Outstanding items") {
                if patientAlerts.isEmpty && model.error == nil {
                    Label("No outstanding completeness items", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.muted)
                } else {
                    ForEach(patientAlerts) { alert in
                        Label {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(alert.label)
                                Text(alert.high ? "High priority" : "Standard priority")
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        } icon: {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(alert.high ? Theme.red : Theme.amber)
                        }
                    }
                }
            }

            Section("Scans") {
                NavigationLink {
                    PatientScansView(patient: patient)
                } label: {
                    Label("View imaging scans", systemImage: "doc.viewfinder")
                }
            }

            if let error = model.error {
                Section("Refresh status") {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(Theme.red)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(patient.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List {
            Section("Account") {
                LabeledContent("Signed in as", value: model.session?.user.email ?? "PRISM account")
                Button("Sign Out", role: .destructive) {
                    Task { await model.signOut() }
                }
            }

            Section("App lock") {
                Label("Face ID or Touch ID", systemImage: "faceid")
                Text("PRISM Connect locks when it leaves the screen. Your iPhone passcode is the fallback.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }

            Section("PRISM Connect") {
                Text("Secure mobile access to PRISM clinical alerts and patient records.")
                    .foregroundStyle(Theme.muted)
                if let updated = model.lastUpdatedAt {
                    LabeledContent("Last refreshed", value: updated.formatted(date: .abbreviated, time: .shortened))
                }
                NavigationLink {
                    DesktopConnectView()
                } label: {
                    Label("Connect Desktop", systemImage: "desktopcomputer")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Settings")
    }
}
