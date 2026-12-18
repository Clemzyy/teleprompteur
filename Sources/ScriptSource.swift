import Foundation

enum SourceError: LocalizedError {
    case invalidURL
    case http(Int)
    case empty

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "L'adresse de la source n'est pas valide. Colle l'adresse complète (https://…)."
        case .http(404):
            return "Source introuvable (erreur 404). Vérifie l'adresse."
        case .http(403):
            return "GitHub limite le nombre de téléchargements. Réessaie dans quelques minutes."
        case .http(let code):
            return "Le serveur a répondu avec l'erreur \(code)."
        case .empty:
            return "La source ne contient aucun script."
        }
    }
}

/// Télécharge les scripts depuis la source partagée.
///
/// - Gist GitHub (`https://gist.github.com/<compte>/<id>`) : chaque fichier du Gist donne un ou
///   plusieurs scripts. Passe par l'API GitHub, donc toujours à jour (pas de cache).
/// - N'importe quelle autre adresse d'un fichier texte, Markdown ou JSON.
enum ScriptSource {
    static func fetch(from raw: String) async throws -> [Script] {
        let address = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let gistID = gistID(from: address) {
            return try await fetchGist(id: gistID)
        }
        guard let url = URL(string: address), let scheme = url.scheme, scheme.hasPrefix("http") else {
            throw SourceError.invalidURL
        }
        let data = try await get(url)
        let scripts = ScriptParser.parse(data: data, fileName: url.lastPathComponent, keyPrefix: address)
        if scripts.isEmpty { throw SourceError.empty }
        return scripts
    }

    // MARK: - Gist

    private struct GistResponse: Decodable {
        let files: [String: GistFile]
    }

    private struct GistFile: Decodable {
        let filename: String
        let content: String?
        let truncated: Bool?
        let raw_url: String?
    }

    static func gistID(from address: String) -> String? {
        if isHexID(address) { return address }
        guard let url = URL(string: address), let host = url.host?.lowercased() else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        if host == "gist.github.com" {
            return parts.last(where: isHexID)
        }
        if host == "gist.githubusercontent.com", parts.count >= 2, isHexID(parts[1]) {
            return parts[1]
        }
        if host == "api.github.com", parts.count >= 2, parts[0] == "gists", isHexID(parts[1]) {
            return parts[1]
        }
        return nil
    }

    private static func isHexID(_ s: String) -> Bool {
        s.count >= 20 && s.allSatisfy { $0.isHexDigit }
    }

    private static func fetchGist(id: String) async throws -> [Script] {
        guard let url = URL(string: "https://api.github.com/gists/\(id)") else { throw SourceError.invalidURL }
        let data = try await get(url, accept: "application/vnd.github+json")
        let gist = try JSONDecoder().decode(GistResponse.self, from: data)
        var scripts: [Script] = []
        for file in gist.files.values.sorted(by: { $0.filename < $1.filename }) {
            let lower = file.filename.lowercased()
            if lower.hasPrefix("_") || lower.hasPrefix("readme") { continue }
            var content = file.content ?? ""
            if file.truncated == true || file.content == nil,
               let raw = file.raw_url, let rawURL = URL(string: raw) {
                let rawData = try await get(rawURL)
                content = String(data: rawData, encoding: .utf8) ?? ""
            }
            scripts += ScriptParser.parse(text: content, fileName: file.filename, keyPrefix: "gist:\(id)/\(file.filename)")
        }
        if scripts.isEmpty { throw SourceError.empty }
        return scripts
    }

    // MARK: - Réseau

    private static func get(_ url: URL, accept: String? = nil) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 20)
        request.setValue("Teleprompteur-iOS", forHTTPHeaderField: "User-Agent")
        if let accept { request.setValue(accept, forHTTPHeaderField: "Accept") }
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw SourceError.http(http.statusCode)
        }
        return data
    }
}
