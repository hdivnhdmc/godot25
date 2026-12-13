extends VBoxContainer
## Account Management Screen: Official Microsoft OAuth 2.0 PKCE + Local Offline Profile.

var _status_lbl: Label
var _username_lbl: Label
var _uuid_lbl: Label
var _signin_btn: Button
var _signout_btn: Button
var _offline_input: LineEdit
var _offline_err_lbl: Label


func _ready() -> void:
	AccountManager.load_saved_offline_account()
	_build_ui()
	_refresh()
	EventBus.account_updated.connect(func(_a) -> void: _refresh())
	EventBus.account_logged_out.connect(_refresh)


func _build_ui() -> void:
	var title := Label.new()
	title.text = "Accounts (Microsoft & Offline Profile)"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)

	# Active Account Card
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style(ThemeFactory.COLOR_CYAN))
	add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	_username_lbl = Label.new()
	_username_lbl.add_theme_font_size_override("font_size", 22)
	box.add_child(_username_lbl)

	_uuid_lbl = Label.new()
	_uuid_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
	box.add_child(_uuid_lbl)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_status_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	box.add_child(btn_row)

	_signin_btn = Button.new()
	_signin_btn.text = "Sign In with Microsoft (OAuth PKCE)"
	_signin_btn.custom_minimum_size = Vector2(260, 48)
	_signin_btn.pressed.connect(func() -> void:
		var res := AccountManager.sign_in_microsoft()
		if not res.get("ok", false):
			_status_lbl.text = "Sign-in unavailable: %s" % str(res.get("error_message", ""))
	)
	btn_row.add_child(_signin_btn)

	_signout_btn = Button.new()
	_signout_btn.text = "Sign Out"
	_signout_btn.custom_minimum_size = Vector2(130, 48)
	_signout_btn.pressed.connect(func() -> void: AccountManager.sign_out())
	btn_row.add_child(_signout_btn)

	# Offline / Local Profile Card
	var off_card := PanelContainer.new()
	off_card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style(ThemeFactory.COLOR_PURPLE))
	add_child(off_card)

	var off_box := VBoxContainer.new()
	off_box.add_theme_constant_override("separation", 10)
	off_card.add_child(off_box)

	var off_title := Label.new()
	off_title.text = "Offline / Local Profile (Singleplayer & LAN)"
	off_title.add_theme_font_size_override("font_size", 17)
	off_box.add_child(off_title)

	var off_row := HBoxContainer.new()
	off_row.add_theme_constant_override("separation", 10)
	off_box.add_child(off_row)

	_offline_input = LineEdit.new()
	_offline_input.placeholder_text = "Enter username (3-16 chars, e.g. Player1)..."
	_offline_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offline_input.custom_minimum_size = Vector2(240, 46)
	off_row.add_child(_offline_input)

	var create_off_btn := Button.new()
	create_off_btn.text = "Create Offline Account"
	create_off_btn.custom_minimum_size = Vector2(200, 46)
	create_off_btn.pressed.connect(_on_create_offline)
	off_row.add_child(create_off_btn)

	_offline_err_lbl = Label.new()
	_offline_err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_offline_err_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
	_offline_err_lbl.text = "Note: Offline profiles work for singleplayer and LAN worlds only (cannot join online-mode licensed servers)."
	off_box.add_child(_offline_err_lbl)


func _on_create_offline() -> void:
	var res := AccountManager.create_offline_account(_offline_input.text)
	if not res.get("ok", false):
		_offline_err_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_ERROR)
		_offline_err_lbl.text = str(res.get("error_message", "Invalid username"))
	else:
		_offline_err_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_SUCCESS)
		_offline_err_lbl.text = "Offline profile '%s' activated." % AccountManager.get_username()


func _refresh() -> void:
	if AccountManager.is_authenticated():
		_username_lbl.text = AccountManager.get_username()
		_uuid_lbl.text = "UUID: %s" % str(AppState.active_account.get("uuid", ""))
		if AccountManager.is_offline():
			_status_lbl.text = "Status: Offline Local Profile (Singleplayer / LAN only)"
		else:
			_status_lbl.text = "Status: Authenticated & Licensed (Microsoft OAuth)"
		_signout_btn.disabled = false
	else:
		_username_lbl.text = "Not Signed In"
		_uuid_lbl.text = "UUID: —"
		_status_lbl.text = "Status: Sign in with Microsoft or create an Offline Profile below."
		_signout_btn.disabled = true
