# FXNL Minecraft Launcher — Setup Instructions

## Prerequisites
1. **Godot Engine 4.8** (released December 10, 2026) with Android Export Templates installed.
2. **Android Studio / Android SDK** (Compile SDK 34, Min SDK 26, Build-Tools 34.0.0, JDK 17).
3. **Android NDK r25c+** (if building native C/C++ GL4ES / LWJGL bridges).

## Project Opening
1. Extract `FXNL_Minecraft_Launcher.zip`.
2. Open Godot Engine 4.8 -> **Import** -> select `FXNL_Minecraft_Launcher/project.godot`.
3. Install Android Build Template via **Project -> Install Android Build Template** in Godot.
4. Copy `android/manifests/AndroidManifest.xml`, `android/plugins/fxnl_bridge.gdap`, and the compiled `fxnl-launcher-plugin-release.aar` into `res://android/plugins/`.
