import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var settings: PrompterSettings
    @EnvironmentObject private var store: ScriptStore
    @Environment(\.dismiss) private var dismiss

    @State private var testMessage: String?
    @State private var isTesting = false
    @State private var showFolderPicker = false
    @State private var folderError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://gist.github.com/…", text: $settings.sourceURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    HStack {
                        Button("Coller l'adresse") {
                            if let s = UIPasteboard.general.string {
                                settings.sourceURL = s.trimmingCharacters(in: .whitespacesAndNewlines)
                            }
                        }
                        .buttonStyle(.borderless)
                        Spacer()
                        Button(isTesting ? "…" : "Récupérer maintenant") {
                            Task { await testSource() }
                        }
                        .buttonStyle(.borderless)
                        .disabled(settings.sourceURL.isEmpty || isTesting)
                    }
                    if let testMessage {
                        Text(testMessage).font(.footnote)
                    }
                } header: {
                    Text("Source partagée")
                } footer: {
                    Text("Adresse d'un Gist GitHub (chaque fichier = un script) ou d'un fichier texte / JSON en ligne. Les scripts sont récupérés à l'ouverture de l'app et quand tu tires la liste vers le bas.")
                }

                Section {
                    sliderRow("Vitesse", value: $settings.speed, range: 5...250, step: 5, display: "\(Int(settings.speed))")
                    sliderRow("Taille", value: $settings.fontSize, range: 16...90, step: 1, display: "\(Int(settings.fontSize))")
                    Toggle("Colonne étroite sous l'objectif", isOn: $settings.narrowColumn)
                    if settings.narrowColumn {
                        sliderRow("Largeur de la colonne", value: $settings.columnWidth, range: 0.35...1, step: 0.05,
                                  display: "\(Int(settings.columnWidth * 100)) %")
                    } else {
                        sliderRow("Marges", value: $settings.margin, range: 0...120, step: 2, display: "\(Int(settings.margin))")
                    }
                    sliderRow("Hauteur de la zone", value: $settings.zoneHeight, range: 0.2...0.8, step: 0.05,
                              display: "\(Int(settings.zoneHeight * 100)) %")
                    sliderRow("Fond sombre", value: $settings.backgroundOpacity, range: 0...1, step: 0.05,
                              display: "\(Int(settings.backgroundOpacity * 100)) %")
                    Toggle("Texte centré", isOn: $settings.centerText)
                    Toggle("Texte en miroir", isOn: $settings.mirrorText)
                    Toggle("Défiler dès que l'enregistrement démarre", isOn: $settings.autoScroll)
                } header: {
                    Text("Texte")
                } footer: {
                    Text("La colonne étroite garde le texte au centre, juste sous l'objectif : tes yeux bougent moins et ton regard reste dans la caméra.")
                }

                Section {
                    Picker("Compte à rebours", selection: $settings.countdown) {
                        Text("Aucun").tag(0)
                        Text("3 s").tag(3)
                        Text("5 s").tag(5)
                        Text("10 s").tag(10)
                    }
                    Picker("Qualité", selection: $settings.quality) {
                        ForEach(VideoQuality.allCases) { q in
                            Text(q.rawValue).tag(q)
                        }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Caméra avant (selfie)", isOn: $settings.useFrontCamera)
                    Toggle("Vidéo en miroir (caméra avant)", isOn: $settings.mirrorVideo)
                    Toggle("Fichiers plus légers (HEVC)", isOn: $settings.useHEVC)
                } header: {
                    Text("Enregistrement")
                } footer: {
                    Text("Toujours en vertical, 30 images par seconde. Désactive HEVC si un logiciel n'arrive pas à lire les vidéos (H.264, plus compatible mais plus lourd).")
                }

                Section {
                    Toggle("Photos", isOn: $settings.saveToPhotos)
                    Toggle("Fichiers", isOn: $settings.saveToFiles)
                } header: {
                    Text("Sauvegarde des vidéos")
                } footer: {
                    Text("Dans l'app Fichiers : Sur mon iPhone > Prompteur > Vidéos.")
                }

                Section {
                    if settings.exportBookmark == nil {
                        Button {
                            showFolderPicker = true
                        } label: {
                            Label("Choisir le dossier", systemImage: "folder.badge.plus")
                        }
                    } else {
                        Toggle("Envoyer chaque vidéo", isOn: $settings.exportEnabled)
                        HStack {
                            Label(settings.exportFolderName.isEmpty ? "Dossier choisi" : settings.exportFolderName,
                                  systemImage: "folder")
                            Spacer()
                            Button("Changer") { showFolderPicker = true }
                                .buttonStyle(.borderless)
                        }
                        Button("Oublier ce dossier", role: .destructive) {
                            settings.exportBookmark = nil
                            settings.exportFolderName = ""
                        }
                    }
                    if let folderError {
                        Text(folderError).font(.footnote).foregroundColor(.red)
                    }
                } header: {
                    Text("Envoi vers le PC")
                } footer: {
                    Text("Choisis une fois le dossier rushes dans OneDrive (Bureau > Claude > Créa Vidéo > rushes). Chaque vidéo y est copiée, puis OneDrive l'envoie sur ton PC. L'app OneDrive doit être installée et connectée.")
                }

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .fileImporter(isPresented: $showFolderPicker, allowedContentTypes: [.folder]) { result in
                switch result {
                case .success(let url):
                    do {
                        settings.exportBookmark = try ExportFolder.makeBookmark(for: url)
                        settings.exportFolderName = url.lastPathComponent
                        settings.exportEnabled = true
                        folderError = nil
                    } catch {
                        folderError = "Impossible d'utiliser ce dossier : \(error.localizedDescription)"
                    }
                case .failure(let error):
                    folderError = error.localizedDescription
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
    }

    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>,
                           step: Double, display: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(display).foregroundColor(.secondary).monospacedDigit()
            }
            Slider(value: value, in: range, step: step)
        }
    }

    private func testSource() async {
        isTesting = true
        defer { isTesting = false }
        do {
            let scripts = try await ScriptSource.fetch(from: settings.sourceURL)
            let result = store.merge(scripts)
            testMessage = "✅ \(scripts.count) script(s) trouvé(s). " +
                LibraryView.summary(added: result.added, updated: result.updated)
        } catch {
            testMessage = "❌ \(error.localizedDescription)"
        }
    }
}
