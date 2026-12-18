import Foundation
import Photos

/// Range la vidéo enregistrée dans Photos et/ou dans l'app Fichiers (Sur mon iPhone > Prompteur > Vidéos).
enum VideoSaver {
    static var videosFolder: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = docs.appendingPathComponent("Vidéos", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func newFileName() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return "Prompteur \(formatter.string(from: Date())).mov"
    }

    /// Renvoie un message court à afficher à l'utilisateur.
    static func store(recording tempURL: URL, toPhotos: Bool, toFiles: Bool) async -> String {
        var messages: [String] = []
        var keptInFiles = false

        func copyToFiles() -> Bool {
            let dest = videosFolder.appendingPathComponent(newFileName())
            do {
                try FileManager.default.copyItem(at: tempURL, to: dest)
                return true
            } catch {
                messages.append("Erreur Fichiers : \(error.localizedDescription)")
                return false
            }
        }

        if toFiles {
            keptInFiles = copyToFiles()
            if keptInFiles { messages.append("Enregistrée dans Fichiers") }
        }

        if toPhotos {
            var savedInPhotos = false
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            if status == .authorized || status == .limited {
                do {
                    try await PHPhotoLibrary.shared().performChanges {
                        _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: tempURL)
                    }
                    savedInPhotos = true
                    messages.append("Enregistrée dans Photos")
                } catch {
                    messages.append("Erreur Photos : \(error.localizedDescription)")
                }
            } else {
                messages.append("Accès à Photos refusé (Réglages > Prompteur)")
            }
            if !savedInPhotos && !keptInFiles {
                keptInFiles = copyToFiles()
                if keptInFiles { messages.append("Copie gardée dans Fichiers") }
            }
        }

        if !toPhotos && !toFiles {
            // Aucune destination choisie : on garde quand même la vidéo pour ne rien perdre.
            if copyToFiles() { messages.append("Enregistrée dans Fichiers") }
        }

        try? FileManager.default.removeItem(at: tempURL)
        return messages.joined(separator: "\n")
    }
}
