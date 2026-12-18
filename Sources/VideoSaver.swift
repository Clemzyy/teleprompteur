import Foundation
import Photos

/// Range la vidéo enregistrée dans Photos, dans l'app Fichiers (Sur mon iPhone > Prompteur > Vidéos)
/// et/ou dans le dossier d'envoi vers le PC.
enum VideoSaver {
    struct Outcome {
        var message: String
        /// Marque-page du dossier d'envoi, rafraîchi s'il était périmé.
        var refreshedBookmark: Data?
    }

    static var videosFolder: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = docs.appendingPathComponent("Vidéos", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Nom sans espaces, pratique pour le montage sur PC (ex. Prompteur_2026-12-18_14-03-22.mov).
    private static func newFileName() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return "Prompteur_\(formatter.string(from: Date())).mov"
    }

    static func store(recording tempURL: URL, toPhotos: Bool, toFiles: Bool,
                      exportBookmark: Data?) async -> Outcome {
        let name = newFileName()
        var messages: [String] = []
        var keptSomewhere = false
        var refreshed: Data?

        func copyToFiles() -> Bool {
            let dest = videosFolder.appendingPathComponent(name)
            do {
                try FileManager.default.copyItem(at: tempURL, to: dest)
                return true
            } catch {
                messages.append("Erreur Fichiers : \(error.localizedDescription)")
                return false
            }
        }

        if toFiles, copyToFiles() {
            keptSomewhere = true
            messages.append("Enregistrée dans Fichiers")
        }

        if toPhotos {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            if status == .authorized || status == .limited {
                do {
                    try await PHPhotoLibrary.shared().performChanges {
                        _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: tempURL)
                    }
                    keptSomewhere = true
                    messages.append("Enregistrée dans Photos")
                } catch {
                    messages.append("Erreur Photos : \(error.localizedDescription)")
                }
            } else {
                messages.append("Accès à Photos refusé (Réglages > Prompteur)")
            }
        }

        if let bookmark = exportBookmark {
            let result: Result<Data?, Error> = await Task.detached(priority: .userInitiated) {
                Result { try ExportFolder.copy(tempURL, named: name, bookmark: bookmark) }
            }.value
            switch result {
            case .success(let newBookmark):
                refreshed = newBookmark
                keptSomewhere = true
                messages.append("Envoyée vers le PC")
            case .failure(let error):
                messages.append("Envoi vers le PC raté : \(error.localizedDescription)")
            }
        }

        if !keptSomewhere, copyToFiles() {
            // Rien n'a marché ou rien n'était choisi : on garde quand même la vidéo.
            messages.append("Copie gardée dans Fichiers")
        }

        try? FileManager.default.removeItem(at: tempURL)
        return Outcome(message: messages.joined(separator: "\n"), refreshedBookmark: refreshed)
    }
}
