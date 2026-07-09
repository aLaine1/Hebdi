# Test prod sur Android (Pixel 8 / Android Studio)

Procédure pour builder l'APK et tester sur l'émulateur Pixel 8. À ne faire
que lorsque explicitement demandé — la plupart du temps un test dans
l'éditeur Godot (desktop) suffit.

## 1. Lancer l'émulateur Pixel 8

```bash
"$HOME/AppData/Local/Android/Sdk/emulator/emulator.exe" -avd Pixel_8
```

Attendre que l'écran d'accueil Android soit affiché avant de continuer
(sinon `adb install` échoue).

## 2. Builder l'APK avec Godot

Depuis la racine du projet (`C:\Users\antoi\Documents\hebdi`) :

```bash
"/c/Program Files/Godot/Godot.exe" --headless --export-debug "Android" builds/android/hebdi.apk
```

- **Ne pas ajouter** `--install-android-build-template` sauf besoin réel de
  régénérer le template Gradle (`android/build/`) — ce flag écrase
  `AndroidManifest.xml` à chaque fois.
- Le preset `Android` dans `export_presets.cfg` est déjà configuré
  (min_sdk 24, arm64-v8a + x86_64, keystore debug auto-signé).
- Si le build échoue avec une erreur de cache Gradle bizarre (ex. orientation
  qui ne change pas alors que le fichier source est correct), supprimer
  `android/build/build` puis relancer.

## 3. Installer et lancer sur l'émulateur

```bash
"$HOME/AppData/Local/Android/Sdk/platform-tools/adb.exe" install -r builds/android/hebdi.apk
"$HOME/AppData/Local/Android/Sdk/platform-tools/adb.exe" shell monkey -p com.hebdi.app -c android.intent.category.LAUNCHER 1
```

`-r` pour réinstaller par-dessus une version existante sans perdre le
keystore de signature.

## 4. Observer / débugger

Logs :

```bash
"$HOME/AppData/Local/Android/Sdk/platform-tools/adb.exe" logcat -s godot
```

Screenshot :

```bash
"$HOME/AppData/Local/Android/Sdk/platform-tools/adb.exe" exec-out screencap -p > screen.png
```

Puis lire `screen.png` avec l'outil Read.

Simuler un tap (ex. bouton Arroser à ~(536, 1274) sur le Pixel 8 en
1080×2400) :

```bash
"$HOME/AppData/Local/Android/Sdk/platform-tools/adb.exe" shell input tap 536 1274
```

Simuler un swipe (ex. carrousel horizontal) :

```bash
"$HOME/AppData/Local/Android/Sdk/platform-tools/adb.exe" shell input swipe 900 1200 200 1200 300
```

## Repères utiles

- AVD : `Pixel_8` (déjà créé)
- SDK Android : `%USERPROFILE%\AppData\Local\Android\Sdk`
- Godot : `C:\Program Files\Godot\Godot.exe`
- Keystore debug auto-généré : `%APPDATA%\Godot\keystores\debug.keystore`
  (alias `androiddebugkey`, mot de passe `android`)
- Package : `com.hebdi.app`
- Save utilisateur sur device : donnée interne à l'app (pas de fichier
  accessible sans root) — utiliser le mode développeur en jeu pour reset au
  lieu de désinstaller/réinstaller si possible.
