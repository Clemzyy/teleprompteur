import Foundation

/// Transforme un fichier (texte, Markdown ou JSON) en scripts.
///
/// Formats acceptés :
/// - JSON : `{"scripts": [{"title": "...", "text": "..."}]}` ou directement le tableau
///   (les clés `titre` / `texte` marchent aussi) ;
/// - texte : chaque ligne qui commence par `# ` démarre un nouveau script (la ligne = le titre).
///   Sans titre, le nom du fichier sert de titre.
enum ScriptParser {
    private struct Item: Decodable {
        let title: String?
        let titre: String?
        let text: String?
        let texte: String?
    }

    private struct Payload: Decodable {
        let scripts: [Item]
    }

    static func parse(data: Data, fileName: String, keyPrefix: String) -> [Script] {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            return []
        }
        return parse(text: text, fileName: fileName, keyPrefix: keyPrefix)
    }

    static func parse(text raw: String, fileName: String, keyPrefix: String) -> [Script] {
        let text = raw.replacingOccurrences(of: "\r\n", with: "\n")
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
            if let scripts = parseJSON(trimmed, keyPrefix: keyPrefix) {
                return scripts
            }
        }
        return parseText(text, fileName: fileName, keyPrefix: keyPrefix)
    }

    private static func parseJSON(_ json: String, keyPrefix: String) -> [Script]? {
        let data = Data(json.utf8)
        let decoder = JSONDecoder()
        let items: [Item]
        if let payload = try? decoder.decode(Payload.self, from: data) {
            items = payload.scripts
        } else if let array = try? decoder.decode([Item].self, from: data) {
            items = array
        } else if let single = try? decoder.decode(Item.self, from: data), (single.text ?? single.texte) != nil {
            items = [single]
        } else {
            return nil
        }
        return items.compactMap { item in
            let body = (item.text ?? item.texte ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty else { return nil }
            let title = (item.title ?? item.titre ?? "Sans titre").trimmingCharacters(in: .whitespacesAndNewlines)
            return Script(title: title, text: body, sourceKey: "\(keyPrefix)#\(title)")
        }
    }

    private static func parseText(_ text: String, fileName: String, keyPrefix: String) -> [Script] {
        var result: [Script] = []
        var currentTitle = titleFromFileName(fileName)
        var currentLines: [String] = []

        func flush() {
            let body = currentLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !body.isEmpty {
                result.append(Script(title: currentTitle, text: body, sourceKey: "\(keyPrefix)#\(currentTitle)"))
            }
            currentLines = []
        }

        for line in text.components(separatedBy: "\n") {
            if line.hasPrefix("# ") {
                flush()
                currentTitle = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else {
                currentLines.append(line)
            }
        }
        flush()
        return result
    }

    static func titleFromFileName(_ name: String) -> String {
        let base = (name as NSString).deletingPathExtension
        let cleaned = base
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "Sans titre" : cleaned
    }
}
