extends VBoxContainer
## About screen displaying branding, developer credit, and honest implementation status.


func _ready() -> void:
	var title := Label.new()
	title.text = "About FXNL Minecraft Launcher"
	title.add_theme_font_size_override("font_size", 22)
	add_child(title)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style(ThemeFactory.COLOR_PURPLE))
	add_child(card)

	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.text = """Application: FXNL Minecraft Launcher (v%s)
Developer: Mohsen
Engine: Godot 4.8 Mobile + Android Native Kotlin Plugin (FxnlLauncherPlugin)

Architecture & Integrity:
• Official Mojang Piston Meta version_manifest_v2.json retrieval
• Microsoft OAuth 2.0 PKCE + Xbox Live + XSTS + Minecraft Entitlements (EncryptedSharedPreferences)
• Java Runtime discovery & compatibility validation (Java 8 / 17 / 21)
• Mod Loaders: Fabric, Quilt, Forge, NeoForge metadata integration
• Honest Launch Pipeline: Verifies game files, account, Java runtime, and native OpenGL-to-GLES renderer bridge before launching.""" % AppState.APP_VERSION
	card.add_child(lbl)
