import SwiftUI

struct SignInView: View {
    @EnvironmentObject private var model: AppModel
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                ZStack { RoundedRectangle(cornerRadius: 13).fill(Theme.blue).frame(width: 50,height: 50); Text("P").font(.system(size: 30,weight: .bold)) }
                VStack(alignment: .leading, spacing: 1) { Text("PRISM").font(.system(size: 25,weight: .bold,design: .rounded)).tracking(2); Text("CONNECT").font(.caption2.weight(.bold)).tracking(2).foregroundStyle(Theme.blue) }
            }.padding(.top, 36)
            Text("Sign in with your PRISM account to view clinical alerts and patient records.").foregroundStyle(Theme.muted)
            VStack(alignment: .leading, spacing: 15) {
                fieldLabel("EMAIL")
                TextField("clinician@hospital.ie", text: $email).textContentType(.emailAddress).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
                fieldLabel("PASSWORD")
                HStack { Group { if showPassword { TextField("Password", text: $password) } else { SecureField("Password", text: $password) } }.textContentType(.password); Button(showPassword ? "Hide" : "Show") { showPassword.toggle() }.font(.caption).foregroundStyle(Theme.muted) }.padding(12).background(Theme.card,in:RoundedRectangle(cornerRadius:9))
            }.padding(.top, 20)
            if let error = model.error { Text(error).font(.footnote).foregroundStyle(Theme.red).padding(12).frame(maxWidth:.infinity,alignment:.leading).background(Theme.red.opacity(0.12),in:RoundedRectangle(cornerRadius:8)) }
            Button { Task { await model.signIn(email: email,password: password) } } label: { HStack { if model.isLoading { ProgressView().tint(.white) }; Text(model.isLoading ? "Signing in…" : "Sign In").fontWeight(.semibold) }.frame(maxWidth:.infinity).frame(height:50) }.buttonStyle(.borderedProminent).disabled(model.isLoading)
            Spacer()
            Text("Account creation is managed by your organisation administrator.").font(.footnote).foregroundStyle(Theme.muted).frame(maxWidth:.infinity,alignment:.center).padding(.bottom,18)
        }.padding(.horizontal,26).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).background(Theme.background.ignoresSafeArea())
    }
    private func fieldLabel(_ text:String)->some View { Text(text).font(.caption2.weight(.bold)).tracking(1).foregroundStyle(Theme.muted) }
}

struct MainView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection = 0
    var body: some View {
        TabView(selection:$selection) {
            NavigationStack { AlertsListView() }.tabItem { Label("Alerts",systemImage:"exclamationmark.bubble") }.tag(0)
            NavigationStack { PatientListView() }.tabItem { Label("Patients",systemImage:"person.2") }.tag(1)
            NavigationStack { SettingsView() }.tabItem { Label("Settings",systemImage:"gearshape") }.tag(2)
        }.task { if model.alerts.isEmpty && model.patients.isEmpty { await model.refresh() } }.background(Theme.background)
    }
}

struct AlertsListView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        List {
            if let error = model.error { Text(error).foregroundStyle(Theme.red).listRowBackground(Theme.card) }
            if model.isLoading && model.alerts.isEmpty { ProgressView("Loading alerts…").listRowBackground(Theme.background) }
            else if model.alerts.isEmpty { ContentUnavailableView("All up to date",systemImage:"checkmark.circle",description:Text("There are no open completeness alerts." )).listRowBackground(Theme.background) }
            ForEach(model.alerts) { item in NavigationLink { PatientDetailView(patient: model.patients.first { $0.id == item.patientID } ?? Patient(id:item.patientID,name:item.patientName,mrn:item.mrn,hospital_id:nil,family_history:nil)) } label: { HStack(spacing:12) { Circle().fill(item.high ? Theme.red : Theme.amber).frame(width:9,height:9); VStack(alignment:.leading,spacing:4) { HStack { Text(item.patientName).fontWeight(.semibold); Text(item.mrn).foregroundStyle(Theme.muted); if item.shared { Text("SHARED").font(.caption2.weight(.bold)).foregroundStyle(Theme.muted) } }; Text("\(item.label) not completed").font(.subheadline).foregroundStyle(Theme.muted) } } }.listRowBackground(Theme.card) }
        }.scrollContentBackground(.hidden).background(Theme.background).navigationTitle("Alerts").toolbar { ToolbarItem(placement:.topBarTrailing) { Button { Task { await model.refresh() } } label: { Image(systemName:"arrow.clockwise") } } }
    }
}

struct PatientListView: View {
    @EnvironmentObject private var model: AppModel
    @State private var search = ""
    var filtered: [Patient] { model.patients.filter { search.isEmpty || $0.displayName.localizedCaseInsensitiveContains(search) || ($0.mrn ?? "").localizedCaseInsensitiveContains(search) } }
    var body: some View { List(filtered) { patient in NavigationLink { PatientDetailView(patient:patient) } label: { VStack(alignment:.leading,spacing:4) { Text(patient.displayName).fontWeight(.semibold); Text(patient.mrn ?? "No MRN").font(.subheadline).foregroundStyle(Theme.muted) } }.listRowBackground(Theme.card) }.scrollContentBackground(.hidden).background(Theme.background).navigationTitle("Patients").searchable(text:$search,prompt:"Name or MRN") }
}

struct PatientDetailView: View {
    let patient: Patient
    var body: some View { List { Section("Patient") { LabeledContent("Name",value:patient.displayName); LabeledContent("MRN",value:patient.mrn ?? "—") }; Section("Clinical overview") { Text("Patient data is protected by your PRISM organisation access.").foregroundStyle(Theme.muted); Text("Detailed results and imaging are available in PRISM Connect.").foregroundStyle(Theme.muted) } }.scrollContentBackground(.hidden).background(Theme.background).navigationTitle(patient.displayName).navigationBarTitleDisplayMode(.inline) }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View { List { Section("Account") { LabeledContent("Signed in as",value:model.session?.user.email ?? "PRISM account"); Button("Sign Out",role:.destructive) { Task { await model.signOut() } } }; Section("PRISM Connect") { Text("Secure mobile access to PRISM clinical alerts and patient records.").foregroundStyle(Theme.muted) } }.scrollContentBackground(.hidden).background(Theme.background).navigationTitle("Settings") }
}
