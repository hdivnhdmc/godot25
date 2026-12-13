# Build Instructions (Android Plugin AAR + Godot 4.8 APK)

## 1. Build the Android Native Plugin (`FxnlLauncherPlugin`)
```bash
cd android/build
# Resolves org.godotengine:godot:4.8.0.stable via Maven Central
./gradlew assembleRelease
```
Copy `build/outputs/aar/fxnl-launcher-plugin-release.aar` to `android/plugins/fxnl-launcher-plugin-release.aar`.

## 2. Export Android APK from Godot 4.8
1. Open `project.godot` in Godot 4.8.
2. Go to **Project -> Export... -> Android**.
3. Verify `FxnlLauncherPlugin` is enabled under **Plugins**.
4. Configure your Debug/Release Keystore in `export_presets.cfg` or the Export UI.
5. Click **Export Project...** -> save `fxnl-minecraft-launcher.apk`.

## 3. Install on Device
```bash
adb install -r build/fxnl-minecraft-launcher.apk
```
