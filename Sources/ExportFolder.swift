import Foundation

/// Dossier choisi une fois dans l'app Fichiers (par exemple OneDrive > Bureau > Claude > Créa Vidéo > rushes)
/// où chaque vidéo est copiée automatiquement. L'app garde un « marque-page » sécurisé vers ce dossier.
enum ExportFolder {
    enum ExportError: LocalizedError {
        case unavailable
        var errorDescription: String? {
            "Dossier d'envoi introuvable. Choisis-le de nouveau dans les réglages."
        }
    }

    static func makeBookmark(for url: URL) throws -> Data {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        return try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    /// Copie `file` dans le dossier. Renvoie un marque-page rafraîchi s'il était périmé.
    static func copy(_ file: URL, named name: String, bookmark: Data) throws -> Data? {
        var stale = false
        guard let folder = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil,
                                    bookmarkDataIsStale: &stale) else {
            throw ExportError.unavailable
        }
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }

        let destination = folder.appendingPathComponent(name)
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(writingItemAt: destination, options: .forReplacing,
                                       error: &coordinationError) { target in
            do {
                if FileManager.default.fileExists(atPath: target.path) {
                    try FileManager.default.removeItem(at: target)
                }
                try FileManager.default.copyItem(at: file, to: target)
            } catch {
                copyError = error
            }
        }
        if let error = coordinationError ?? copyError { throw error }

        if stale {
            return try? folder.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        }
        return nil
    }
}
