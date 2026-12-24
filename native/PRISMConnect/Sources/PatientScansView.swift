import QuickLook
import SwiftUI

struct PatientScansView: View {
    @EnvironmentObject private var model: AppModel
    let patient: Patient

    @State private var documents: [ClinicalDocument] = []
    @State private var isLoading = true
    @State private var loadingDocumentID: String?
    @State private var error: String?
    @State private var previewURL: URL?
    @State private var downloadedURL: URL?

    var body: some View {
        List {
            Section {
                Text("Imaging for \(patient.displayName)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            .listRowBackground(Theme.background)

            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.red)
                    Button("Try again") { Task { await loadScans() } }
                }
                .listRowBackground(Theme.card)
            } else if isLoading && documents.isEmpty {
                ProgressView("Loading scans…")
                    .listRowBackground(Theme.background)
            } else if documents.isEmpty {
                ContentUnavailableView(
                    "No imaging scans",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("No imaging records have been uploaded for this patient.")
                )
                .listRowBackground(Theme.background)
            }

            ForEach(documents) { document in
                Button {
                    open(document)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: document.file_path == nil ? "doc" : "doc.viewfinder")
                            .font(.title3)
                            .foregroundStyle(document.file_path == nil ? Theme.muted : Theme.blue)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(document.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.foreground)
                                .multilineTextAlignment(.leading)
                            Text([document.type, document.doc_date, document.clinician]
                                .compactMap { $0?.isEmpty == false ? $0 : nil }
                                .joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                                .multilineTextAlignment(.leading)
                            if document.file_path == nil {
                                Text("No file attached")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(Theme.amber)
                            }
                        }
                        Spacer(minLength: 4)
                        if loadingDocumentID == document.id {
                            ProgressView()
                        } else if document.file_path != nil {
                            Image(systemName: "arrow.up.right.square")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(document.file_path == nil || loadingDocumentID != nil)
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Scans")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await loadScans() }
                } label: {
                    if isLoading { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                }
                .disabled(isLoading)
                .accessibilityLabel("Refresh scans")
            }
        }
        .task { await loadScans() }
        .quickLookPreview($previewURL)
        .onChange(of: previewURL) { _, value in
            if value == nil { removeDownloadedFile() }
        }
        .onDisappear {
            if previewURL == nil { removeDownloadedFile() }
        }
    }

    private func loadScans() async {
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            documents = try await model.scans(patientID: patient.id)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func open(_ document: ClinicalDocument) {
        guard document.file_path != nil, loadingDocumentID == nil else { return }
        loadingDocumentID = document.id
        error = nil
        Task {
            defer { loadingDocumentID = nil }
            do {
                let url = try await model.downloadScan(document)
                downloadedURL = url
                previewURL = url
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func removeDownloadedFile() {
        guard let downloadedURL else { return }
        try? FileManager.default.removeItem(at: downloadedURL)
        self.downloadedURL = nil
    }
}
