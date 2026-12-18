# Prompteur : mode d'emploi

Un téléprompteur gratuit pour iPhone. Le texte défile en haut de l'écran, juste sous la caméra,
pendant que tu te filmes. Le texte n'apparaît pas dans la vidéo.

## 1. Installer l'app

1. Sur l'iPhone, ouvre ce lien dans Safari :
   **https://github.com/Clemzyy/teleprompteur/releases/download/latest/Teleprompteur.ipa**
   (ou va sur https://github.com/Clemzyy/teleprompteur/releases et touche `Teleprompteur.ipa`).
2. Ouvre le fichier avec ton outil de signature habituel, signe-le et installe-le, comme pour tes autres .ipa.
3. Au premier lancement, accepte l'accès à la **caméra**, au **micro** et à **Photos**.
   Si tu as refusé par erreur, va dans Réglages > Prompteur.

Chaque fois que l'app est modifiée, GitHub recompile tout seul. Le même lien donne
toujours la dernière version : il suffit de la retélécharger et de la re-signer.

## 2. Tourner une vidéo

- Dans la liste, touche un script : la caméra s'ouvre avec le texte en haut.
- **Bouton rouge** : compte à rebours, puis enregistrement. Le texte commence à défiler tout seul.
  Touche-le encore pour arrêter.
- **Toucher l'écran** : pause ou reprise du défilement.
- **Glisser le texte** avec le doigt : revenir en arrière ou avancer.
- Boutons du bas : tortue et lièvre (vitesse), A- et A+ (taille du texte), ⏮ (retour au début), ▶︎/⏸.
- Le bouton « … » permet de changer de caméra (avant ou arrière) et d'ouvrir les réglages.
- À la fin, la vidéo est rangée dans **Photos** et/ou dans **Fichiers > Sur mon iPhone > Prompteur > Vidéos**
  (au choix dans les réglages).

Astuce : garde les yeux sur la petite flèche jaune, tout en haut. Ton regard reste
alors presque dans l'objectif.

### Réglages (roue dentée)

Colonne étroite sous l'objectif (activée par défaut, largeur réglable), vitesse, taille du texte,
marges, hauteur de la zone de texte, fond sombre, texte centré,
texte en miroir (pour un prompteur à vitre), compte à rebours (0, 3, 5 ou 10 s),
qualité 1080p ou 4K (toujours en vertical, à 30 images par seconde), caméra avant ou arrière,
vidéo en miroir, format HEVC (fichiers plus légers) ou H.264 (plus compatible).

## 3. Recevoir les scripts écrits par Claude

Les scripts passent par un **Gist secret** sur ton compte GitHub : un petit dossier de fichiers
texte en ligne, que seuls ceux qui ont le lien peuvent voir.

**Une seule fois :**
1. Sur l'iPhone, copie le lien de ton Gist. Claude te l'a donné ; on le retrouve aussi sur
   https://gist.github.com une fois connecté (Gist « Scripts Prompteur »).
   Il ressemble à `https://gist.github.com/Clemzyy/xxxxxxxx…`.
2. Dans l'app : roue dentée > **Source partagée** > « Coller l'adresse » > « Récupérer maintenant ».

**Ensuite :** dès que Claude a écrit un script, ouvre l'app ou **tire la liste vers le bas**.
Le nouveau script apparaît avec une petite icône de nuage. Si Claude modifie un script,
il est mis à jour dans l'app.

Autres façons d'ajouter un script (bouton **+**) :
- **Écrire ou coller un texte** ;
- **Importer depuis Fichiers** : un fichier `.txt`, `.md` ou `.json` depuis iCloud Drive,
  OneDrive ou l'iPhone.

## 4. Pour Claude : écrire un script dans la source

Un script = un fichier texte dans le Gist. La première ligne `# Titre` donne le titre ;
le reste est le texte lu au prompteur. Sans ligne `#`, le nom du fichier sert de titre.
Un même fichier peut contenir plusieurs scripts : chaque ligne `# Titre` en commence un nouveau.

```text
# Pourquoi le ciel est bleu ?
Tu t'es déjà demandé pourquoi le ciel est bleu ?
…
```

Commandes (avec `gh`, déjà connecté au compte) ; `<ID>` est l'identifiant du Gist,
c'est-à-dire la fin de son adresse :

```bash
# Ajouter un nouveau script (le nom du fichier local devient le nom dans le Gist)
gh gist edit <ID> --add trous-noirs.txt

# Remplacer un script existant
gh gist edit <ID> --filename trous-noirs.txt trous-noirs.txt

# Supprimer un script du Gist (l'app garde sa copie)
gh gist edit <ID> --remove trous-noirs.txt

# Voir les fichiers du Gist
gh gist view <ID> --files
```

Le format JSON est aussi accepté : `{"scripts": [{"title": "…", "text": "…"}]}`.
Les fichiers dont le nom commence par `_` ou `README` sont ignorés.

Conseils d'écriture pour le prompteur : des phrases courtes, un paragraphe par idée,
une ligne vide entre les paragraphes, et les chiffres écrits comme on les dit.

## 5. Pour modifier l'app

Le code est dans ce dossier (SwiftUI + AVFoundation, iOS 16 minimum). Le projet Xcode est généré
par XcodeGen (`project.yml`). Chaque `git push` sur `main` relance le workflow
`.github/workflows/build.yml` : il compile sur un Mac de GitHub, sans signature, puis publie
`Teleprompteur.ipa` comme artefact et dans la release `latest`.
