# Mirror

Miroir caméra de la barre des menus, pour vérifier sa tête et son cadrage avant une réunion,
en remplacement de Photo Booth. Un seul fichier Swift (`Sources/main.swift`), sans projet Xcode,
sur le même modèle que `~/dev/alex/backpack`.

- **Clic** : l'image de la caméra s'ouvre sous l'icône, en miroir. Un autre clic, Échap ou un
  clic ailleurs la referme, et la caméra s'éteint avec elle (`popoverDidClose`).
- **Clic droit** : choix de la caméra (dès qu'il y en a plusieurs, iPhone compris), grille de
  cadrage en tiers, ouverture à la connexion.
- **Rien n'est enregistré** : pas de photo, pas de fichier, juste l'aperçu.
- **L'icône** est dessinée à chaque construction par `Tools/make-icon.swift`, dans le style de
  celle de Backpack.
- **Construire** : `./build-app.sh` (dans `build/`) ou `./build-app.sh --install`
  (copie dans `/Applications` et relance). La signature ad hoc change à chaque construction :
  macOS peut redemander l'accès à la caméra après une mise à jour.
