# Mirror

Miroir caméra de la barre des menus, pour vérifier sa tête et son cadrage avant une réunion,
en remplacement de Photo Booth. Un seul fichier Swift (`Sources/main.swift`), sans projet Xcode,
sur le même modèle que `~/dev/alex/backpack`.

- **Clic** : l'image de la caméra s'ouvre sous l'icône, en miroir. Un autre clic, Échap ou un
  clic ailleurs la referme, et la caméra s'éteint avec elle (`popoverDidClose`).
- **Clic droit** : choix de la caméra (dès qu'il y en a plusieurs, iPhone compris), grille de
  cadrage en tiers, ouverture à la connexion.
- **Rien n'est enregistré** : pas de photo, pas de fichier, juste l'aperçu.
- **L'icône** est dessinée à chaque construction par `Tools/make-icon/main.swift`, avec le
  même miroir à main que la barre des menus (`Sources/HandMirror.swift`), dans le style de
  celle de Backpack. Le reflet suit la convention de Lucide (`mirror-round`) : deux traits
  obliques séparés, un court près du bord et un long au milieu.
- **Construire** : `./build-app.sh` (dans `build/`) ou `./build-app.sh --install`
  (copie dans `/Applications` et relance). La signature ad hoc fixe
  son exigence sur l'identifiant `local.mirror` : sans elle, l'exigence suit le hash du binaire
  et macOS redemande l'accès à la caméra à chaque construction.
