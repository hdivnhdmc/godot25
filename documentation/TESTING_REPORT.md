# FXNL Minecraft Launcher — Testing Report

## 1. Executed & Passed (Static & Structural Verification)
Executed `python3 tests/validate_project.py` in the build environment:
- `test_required_files`: **PASS** — Verified `project.godot` (Godot 4.8 Mobile), `export_presets.cfg`, PNG visual assets, theme resource, `AndroidManifest.xml`, `fxnl_bridge.gdap`, `build.gradle.kts` (`4.8.0.stable`), `FxnlLauncherPlugin.kt`, and JSON configs.
- `test_json_files`: **PASS** — Verified valid JSON syntax in `data/java_compatibility_matrix.json` and `data/default_touch_layout.json`.
- `test_android_manifest_xml`: **PASS** — Verified well-formed XML in `android/manifests/AndroidManifest.xml`.
- `test_bridge_methods_present`: **PASS** — Verified all 14 required bridge functions exist in both `AndroidBridge.gd` and `FxnlLauncherPlugin.kt`.
- `test_scene_script_references`: **PASS** — Verified every `res://` reference in all `.tscn` scene files resolves to an existing file.

## 2. Not Executed (Requires Local Godot 4.8 / Android SDK / Physical Device)
Because Godot 4.8, Android SDK, Gradle, and network access are not present in the generation sandbox, the following tests were **NOT** run and must be executed on your local machine/device:
- Gradle AAR compilation (`./gradlew assembleRelease`) and Godot 4.8 APK export.
- First startup, live Mojang `version_manifest_v2.json` retrieval, and version download/cancellation.
- Microsoft OAuth 2.0 PKCE sign-in, entitlement check, and logout.
- Java runtime detection, compatibility enforcement, and actual Minecraft launch/exit/crash reporting on Android hardware.
