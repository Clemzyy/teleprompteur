import Foundation

/// Liste des scripts gardés sur l'appareil (fichier JSON dans Application Support).
final class ScriptStore: ObservableObject {
    @Published private(set) var scripts: [Script] = []
    private let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("scripts.json")
        load()
    }

    var sorted: [Script] {
        scripts.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            scripts = [Script.welcome]
            save()
            return
        }
        scripts = (try? JSONDecoder().decode([Script].self, from: data)) ?? []
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(scripts)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Sauvegarde des scripts impossible : \(error)")
        }
    }

    func upsert(_ script: Script) {
        var s = script
        s.updatedAt = Date()
        if let i = scripts.firstIndex(where: { $0.id == s.id }) {
            scripts[i] = s
        } else {
            scripts.append(s)
        }
        save()
    }

    func delete(_ script: Script) {
        scripts.removeAll { $0.id == script.id }
        save()
    }

    /// Ajoute les scripts reçus ; ceux qui ont la même clé de source sont mis à jour.
    @discardableResult
    func merge(_ incoming: [Script]) -> (added: Int, updated: Int) {
        var added = 0
        var updated = 0
        for new in incoming {
            if let key = new.sourceKey, let i = scripts.firstIndex(where: { $0.sourceKey == key }) {
                if scripts[i].text != new.text || scripts[i].title != new.title {
                    scripts[i].text = new.text
                    scripts[i].title = new.title
                    scripts[i].updatedAt = Date()
                    updated += 1
                }
            } else {
                var s = new
                s.updatedAt = Date()
                scripts.append(s)
                added += 1
            }
        }
        save()
        return (added, updated)
    }
}
