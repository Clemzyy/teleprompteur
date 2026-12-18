import Foundation

/// Un texte à lire au prompteur.
struct Script: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var text: String
    /// Non nil quand le script vient d'une source (Gist, URL, fichier) : sert à le mettre à jour.
    var sourceKey: String? = nil
    var updatedAt: Date = Date()

    static let welcome = Script(
        title: "Bienvenue 👋",
        text: """
        Bienvenue dans ton prompteur !

        Ce texte défile tout seul pendant que tu te filmes. Garde les yeux en haut de l'écran, \
        juste sous la caméra : c'est là que le texte passe.

        Touche l'écran pour mettre en pause ou reprendre. Glisse le texte avec le doigt pour \
        revenir en arrière ou avancer.

        Le bouton rouge lance un compte à rebours, puis l'enregistrement. Le texte n'apparaît \
        pas dans la vidéo.

        Pour recevoir les scripts écrits par Claude, ouvre les réglages (la roue dentée) et \
        colle l'adresse de ta source partagée. Ensuite, tire la liste vers le bas pour actualiser.

        Bon tournage !
        """
    )
}
