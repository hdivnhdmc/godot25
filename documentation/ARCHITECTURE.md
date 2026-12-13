# FXNL Minecraft Launcher — Architecture

## Layer Overview
- **Godot 4 UI Layer (`scenes/`, `scripts/ui/`)**: Responsive landscape/portrait interface with dark graphite + purple/cyan theme (`fxnl_dark_theme.tres`).
- **GDScript Core & Managers (`scripts/core/`, `scripts/managers/`)**: Reactive `AppState`, `EventBus`, `ErrorHandler`, `VersionManager` (live Mojang `version_manifest_v2.json`), `JavaRuntimeManager`, `AccountManager`, `DownloadManager`, `ModManager`, `PackManager`, `SettingsManager`, `FileManager`, and `LaunchManager`.
- **Godot <-> Android Bridge (`AndroidBridge.gd` <-> `FxnlLauncherPlugin.kt`)**: Exposes all 14 structured JSON bridge methods (`initialize_launcher`, `get_device_information`, `get_installed_versions`, `install_minecraft_version`, `cancel_installation`, `get_installation_progress`, `get_java_runtimes`, `select_java_runtime`, `authenticate_microsoft`, `logout_account`, `launch_minecraft`, `stop_minecraft`, `get_launch_status`, `get_diagnostic_logs`).
- **Android Native Layer (`android/native/src/main/java/com/fxnl/launcher/`)**:
  - `MicrosoftAuthManager`: OAuth 2.0 PKCE + Xbox Live + XSTS + Minecraft Services + `EncryptedSharedPreferences` (AES256-GCM).
  - `MinecraftInstallerNative`: Multi-threaded OkHttp downloader with SHA-1 verification and cancellation.
  - `MinecraftLaunchEngine`: Pre-flight verification, classpath assembly, JVM/game argument construction, OpenGL-to-GLES bridge configuration, and `ProcessBuilder` lifecycle monitoring.
