# Build de prod (release signé) sur Android

Procédure pour builder l'APK **signé release** destiné au véritable appareil
de l'utilisateur (par opposition à `android_test_prod.md`, qui utilise le
keystore debug auto-généré sur l'émulateur). À faire uniquement quand une
nouvelle version doit remplacer celle installée chez l'utilisateur, sans lui
faire perdre sa progression.

## Pourquoi une procédure séparée

Android exige que **toute mise à jour d'une app déjà installée soit signée
avec exactement la même clé** que la version en place — sinon l'installation
est refusée (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`) et il faut désinstaller
(perte de toute la progression du joueur). Le keystore debug (auto-généré,
recréé si besoin) ne convient donc pas pour la prod : il faut une clé de
signature **persistante**, générée une seule fois et jamais recréée.

## Le keystore release (généré le 2026-07-24, à ne PAS régénérer)

- Fichier : `%APPDATA%\Godot\keystores\hebdi-release.keystore` (hors du dépôt
  git, comme le debug.keystore — jamais commité).
- Identifiants (path/alias/mot de passe) : `%APPDATA%\Godot\keystores\hebdi-release.credentials.txt`,
  également hors du dépôt. **Ne jamais coller ce mot de passe dans un fichier
  suivi par git** (ni ici, ni dans export_presets.cfg) : Godot lit ces
  identifiants via des variables d'environnement (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`/
  `_USER`/`_PASSWORD`), jamais depuis le fichier de projet — c'est justement
  ce qui permet à `export_presets.cfg` de rester versionné sans exposer de
  secret.
- **Validité 2026-2053.** Perdre ce fichier (ou son mot de passe) rend
  impossible toute future mise à jour en place de l'app déjà installée chez
  l'utilisateur — il faudrait la désinstaller (perte de sa progression) pour
  repartir sur une nouvelle clé. À sauvegarder quelque part de sûr en dehors
  de cette machine (gestionnaire de mots de passe, disque externe...).

## Procédure de build

1. **Bumper la version** dans `export_presets.cfg` (section `[preset.0.options]`) :
   - `version/code` : **incrémenter à chaque nouvelle version envoyée à
     l'utilisateur** (obligatoire — Android n'accepte une mise à jour que si
     le nouveau versionCode est strictement supérieur à l'installé ; Godot
     ne vérifie rien lui-même, c'est manuel).
   - `version/name` : cosmétique (ex. `"1.1.0"`), à ajuster librement.

2. **Builder**, en lisant les identifiants depuis le fichier credentials
   (jamais en dur dans une commande committée) :

   ```bash
   creds="$HOME/AppData/Roaming/Godot/keystores/hebdi-release.credentials.txt"
   export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$(grep '^keystore path:' "$creds" | sed 's/^keystore path: *//')
   export GODOT_ANDROID_KEYSTORE_RELEASE_USER=$(grep '^alias:' "$creds" | sed 's/^alias: *//')
   export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(grep '^password:' "$creds" | sed 's/^password: *//')
   "/c/Program Files/Godot/Godot.exe" --headless --export-release "Android" builds/android/hebdi.apk
   ```

3. **Vérifier la signature** (doit afficher le même SHA-256 à chaque version —
   sinon c'est signé avec la mauvaise clé) :

   ```bash
   "$HOME/AppData/Local/Android/Sdk/build-tools/36.1.0/apksigner.bat" verify --print-certs builds/android/hebdi.apk
   ```

4. **Installer en mise à jour** (jamais `uninstall` avant, sinon la
   progression de l'utilisateur est perdue) :

   ```bash
   "$HOME/AppData/Local/Android/Sdk/platform-tools/adb.exe" install -r builds/android/hebdi.apk
   ```

   `-r` met à jour par-dessus l'install existante : mêmes package name +
   même signature -> les données de l'app (`user://`, save du joueur)
   survivent automatiquement, c'est une garantie de la plateforme Android
   tant que ces deux conditions restent vraies. Les migrations de format de
   save (voir `SaveManager._migrate_vN_to_vN+1`) gèrent le reste côté
   application.

## Vérifié le 2026-07-24

Test réel sur l'émulateur Pixel_8 : progression créée (parcelle arrosée au
stade 1) avec la 1.0.0 (versionCode 1), mise à jour en place vers une build
versionCode 2 signée avec la même clé (`adb install -r`, sans désinstaller) —
`dumpsys package` confirme `firstInstallTime`/`dataDir` inchangés
(différent d'une réinstallation propre) et la progression était toujours
là après la mise à jour.
