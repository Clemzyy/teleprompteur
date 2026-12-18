import SwiftUI
import UniformTypeIdentifiers

/// Écran d'accueil : la liste des scripts.
struct LibraryView: View {
    @EnvironmentObject private var store: ScriptStore
    @EnvironmentObject private var settings: PrompterSettings

    @State private var editing: Script?
    @State private var prompting: Script?
    @State private var showImporter = false
    @State private var showSettings = false
    @State private var isLoading = false
    @State private var alertMessage: String?

    private static let importTypes: [UTType] = {
        var types: [UTType] = [.plainText, .text, .json]
        if let md = UTType(filenameExtension: "md") { types.append(md) }
        return types
    }()

    var body: some View {
        NavigationStack {
            List {
                if settings.sourceURL.isEmpty {
                    Section {
                        Button {
                            showSettings = true
                        } label: {
                            Label("Brancher la source partagée", systemImage: "link.badge.plus")
                        }
                    } footer: {
                        Text("Colle l'adresse du Gist où Claude écrit tes scripts : ils arriveront ici automatiquement.")
                    }
                }

                Section {
                    ForEach(store.sorted) { script in
                        Button {
                            prompting = script
                        } label: {
                            row(script)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.delete(script)
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                            Button {
                                editing = script
                            } label: {
                                Label("Modifier", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                        .contextMenu {
                            Button {
                                prompting = script
                            } label: {
                                Label("Tourner", systemImage: "video")
                            }
                            Button {
                                editing = script
                            } label: {
                                Label("Modifier", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                store.delete(script)
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text("Scripts")
                } footer: {
                    if !settings.sourceURL.isEmpty {
                        Text("Tire la liste vers le bas pour récupérer les nouveaux scripts.")
                    }
                }
            }
            .refreshable { await refresh(silent: false) }
            .navigationTitle("Prompteur")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Réglages")
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    if !settings.sourceURL.isEmpty {
                        Button {
                            Task { await refresh(silent: false) }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(isLoading)
                        .accessibilityLabel("Actualiser")
                    }
                    Menu {
                        Button {
                            editing = Script(title: "", text: "")
                        } label: {
                            Label("Écrire ou coller un texte", systemImage: "doc.on.clipboard")
                        }
                        Button {
                            showImporter = true
                        } label: {
                            Label("Importer depuis Fichiers", systemImage: "folder")
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Ajouter un script")
                }
            }
            .overlay {
                if isLoading {
                    ProgressView("Récupération des scripts…")
                        .padding(20)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
            }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: Self.importTypes,
                          allowsMultipleSelection: true) { result in
                importFiles(result)
            }
            .sheet(item: $editing) { script in
                ScriptEditorView(script: script)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(settings)
                    .environmentObject(store)
            }
            .fullScreenCover(item: $prompting) { script in
                PrompterView(script: script)
                    .environmentObject(settings)
                    .environmentObject(store)
            }
            .alert("Prompteur", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
            .task {
                if !settings.sourceURL.isEmpty {
                    await refresh(silent: true)
                }
            }
        }
    }

    private func row(_ script: Script) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(script.title.isEmpty ? "Sans titre" : script.title)
                .font(.headline)
                .foregroundColor(.primary)
            Text(script.text)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)
            HStack(spacing: 6) {
                if script.sourceKey != nil {
                    Image(systemName: "icloud.and.arrow.down")
                }
                Text(script.updatedAt, style: .date)
                Text("· ~\(Self.readingTime(script.text))")
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    /// Durée de lecture approximative (~150 mots par minute à l'oral).
    static func readingTime(_ text: String) -> String {
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        let seconds = max(1, Int((Double(words) / 150.0 * 60.0).rounded()))
        return seconds < 60 ? "\(seconds) s" : "\(seconds / 60) min \(String(format: "%02d", seconds % 60))"
    }

    private func refresh(silent: Bool) async {
        let address = settings.sourceURL
        guard !address.isEmpty, !isLoading else { return }
        isLoading = !silent
        defer { isLoading = false }
        do {
            let scripts = try await ScriptSource.fetch(from: address)
            let result = store.merge(scripts)
            if !silent || result.added + result.updated > 0 {
                alertMessage = Self.summary(added: result.added, updated: result.updated)
            }
        } catch {
            if !silent { alertMessage = error.localizedDescription }
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            alertMessage = error.localizedDescription
        case .success(let urls):
            var scripts: [Script] = []
            for url in urls {
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    scripts += ScriptParser.parse(data: data, fileName: url.lastPathComponent,
                                                  keyPrefix: "file:\(url.lastPathComponent)")
                }
            }
            if scripts.isEmpty {
                alertMessage = "Aucun texte trouvé dans ce fichier."
            } else {
                let merged = store.merge(scripts)
                alertMessage = Self.summary(added: merged.added, updated: merged.updated)
            }
        }
    }

    static func summary(added: Int, updated: Int) -> String {
        if added == 0 && updated == 0 { return "Tout est déjà à jour." }
        var parts: [String] = []
        if added > 0 { parts.append(added == 1 ? "1 nouveau script" : "\(added) nouveaux scripts") }
        if updated > 0 { parts.append(updated == 1 ? "1 script mis à jour" : "\(updated) scripts mis à jour") }
        return parts.joined(separator: ", ") + "."
    }
}
