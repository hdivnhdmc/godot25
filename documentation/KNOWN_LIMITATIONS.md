# Known Limitations & Honest Status

1. **APK Compilation in Sandbox**: The project is configured for **Godot 4.8** (`4.8/Mobile` and `org.godotengine:godot:4.8.0.stable`), but the generation sandbox does not have Godot 4.8, Android SDK, or Gradle installed, nor outbound internet access. Therefore, no `.apk` binary was compiled or installed onto a device during generation.
2. **Native JRE & Renderer Binaries**: `MinecraftLaunchEngine.kt` requires an Android ARM64 JRE (e.g., Eclipse Temurin / Pojav-compiled OpenJDK with `bin/java` and `libjvm.so`) and an OpenGL-to-GLES translation library (`libgl4es.so` / Zink / VirGL) placed in the app's `runtimes/` directory. Without these binaries, `launch_minecraft()` honestly fails with `MISSING_JAVA_RUNTIME` or `MISSING_RENDERER_BRIDGE` rather than faking a launch.
3. **Java vs Bedrock Shaders**: Java GLSL shader packs (Iris/OptiFine) require OpenGL 3.2+ support (Zink/VirGL) and will not run on GL4ES.
