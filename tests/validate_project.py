import json
import os
import re
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def test_required_files():
    required = [
        "project.godot",
        "export_presets.cfg",
        "assets/icons/app_icon.png",
        "assets/icons/fxnl_logo.png",
        "assets/backgrounds/hero_bg.png",
        "assets/textures/block_pattern.png",
        "assets/themes/fxnl_dark_theme.tres",
        "android/manifests/AndroidManifest.xml",
        "android/plugins/fxnl_bridge.gdap",
        "android/build/build.gradle.kts",
        "android/native/src/main/java/com/fxnl/launcher/FxnlLauncherPlugin.kt",
        "data/java_compatibility_matrix.json",
        "data/default_touch_layout.json",
    ]
    missing = [p for p in required if not os.path.exists(os.path.join(ROOT, p))]
    assert not missing, f"Missing required files: {missing}"


def test_json_files():
    for rel in ["data/java_compatibility_matrix.json", "data/default_touch_layout.json"]:
        with open(os.path.join(ROOT, rel), "r", encoding="utf-8") as f:
            data = json.load(f)
        assert isinstance(data, dict) and len(data) > 0, f"Invalid JSON: {rel}"


def test_android_manifest_xml():
    manifest_path = os.path.join(ROOT, "android/manifests/AndroidManifest.xml")
    tree = ET.parse(manifest_path)
    root = tree.getroot()
    assert root.tag == "manifest"


def test_bridge_methods_present():
    required_methods = [
        "initialize_launcher",
        "get_device_information",
        "get_installed_versions",
        "install_minecraft_version",
        "cancel_installation",
        "get_installation_progress",
        "get_java_runtimes",
        "select_java_runtime",
        "authenticate_microsoft",
        "logout_account",
        "launch_minecraft",
        "stop_minecraft",
        "get_launch_status",
        "get_diagnostic_logs",
    ]
    kt_path = os.path.join(ROOT, "android/native/src/main/java/com/fxnl/launcher/FxnlLauncherPlugin.kt")
    gd_path = os.path.join(ROOT, "scripts/core/android_bridge.gd")
    kt_text = open(kt_path, "r", encoding="utf-8").read()
    gd_text = open(gd_path, "r", encoding="utf-8").read()
    for m in required_methods:
        assert f"fun {m}(" in kt_text, f"Missing Kotlin bridge method: {m}"
        assert f"func {m}(" in gd_text, f"Missing GDScript bridge method: {m}"


def test_scene_script_references():
    for dirpath, _, filenames in os.walk(os.path.join(ROOT, "scenes")):
        for fn in filenames:
            if fn.endswith(".tscn"):
                content = open(os.path.join(dirpath, fn), "r", encoding="utf-8").read()
                for match in re.findall(r'path="res://([^"]+)"', content):
                    target = os.path.join(ROOT, match)
                    assert os.path.exists(target), f"Broken res:// reference in {fn}: {match}"


if __name__ == "__main__":
    tests = [
        test_required_files,
        test_json_files,
        test_android_manifest_xml,
        test_bridge_methods_present,
        test_scene_script_references,
    ]
    for t in tests:
        t()
        print(f"PASS: {t.__name__}")
    print(f"All {len(tests)} static validation checks passed.")
