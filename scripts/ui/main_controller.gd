extends Control
## Main shell controller managing navigation, responsive portrait/landscape layout, header status, and error toasts.

const NAV_ITEMS := [
	{"id": "home", "label": "Home", "scene": "res://scenes/dashboard/dashboard_view.tscn"},
	{"id": "versions", "label": "Versions", "scene": "res://scenes/versions/versions_view.tscn"},
	{"id": "accounts", "label": "Accounts", "scene": "res://scenes/accounts/accounts_view.tscn"},
	{"id": "downloads", "label": "Downloads", "scene": "res://scenes/downloads/downloads_view.tscn"},
	{"id": "mods", "label": "Mods", "scene": "res://scenes/mods/mods_view.tscn"},
	{"id": "resource_packs", "label": "Resource Packs", "scene": "res://scenes/resource_packs/resource_packs_view.tscn"},
	{"id": "shaders", "label": "Shaders", "scene": "res://scenes/shaders/shaders_view.tscn"},
	{"id": "touch_controls", "label": "Touch Controls", "scene": "res://scenes/touch_controls/touch_controls_view.tscn"},
	{"id": "settings", "label": "Settings", "scene": "res://scenes/settings/settings_view.tscn"},
	{"id": "logs", "label": "Logs", "scene": "res://scenes/diagnostics/diagnostics_view.tscn"},
	{"id": "about", "label": "About", "scene": "res://scenes/diagnostics/about_view.tscn"}
]

@onready var nav_list: VBoxContainer = $VBox/BodySplit/SidebarScroll/NavList
@onready var sidebar_scroll: ScrollContainer = $VBox/BodySplit/SidebarScroll
@onready var view_slot: Control = $VBox/BodySplit/ContentHost/ActiveViewSlot
@onready var account_badge: Button = $VBox/HeaderBar/HeaderRow/AccountBadge
@onready var notif_btn: Button = $VBox/HeaderBar/HeaderRow/NotifBtn
@onready var settings_btn: Button = $VBox/HeaderBar/HeaderRow/SettingsShortcutBtn
@onready var error_toast: PanelContainer = $ErrorToast
@onready var toast_label: Label = $ErrorToast/ToastLabel

var _nav_buttons: Dictionary = {}
var _alert_count: int = 0


func _ready() -> void:
	_build_navigation()
	_connect_signals()
	_update_header_account()
	_update_responsive_layout()
	navigate_to(str(SettingsManager.get_value("general", "startup_view", "home")))


func _build_navigation() -> void:
	for item in NAV_ITEMS:
		var btn := Button.new()
		btn.text = item["label"]
		btn.custom_minimum_size = Vector2(180, 48)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func() -> void: navigate_to(item["id"]))
		nav_list.add_child(btn)
		_nav_buttons[item["id"]] = btn


func _connect_signals() -> void:
	EventBus.navigation_requested.connect(navigate_to)
	EventBus.account_updated.connect(func(_a) -> void: _update_header_account())
	EventBus.account_logged_out.connect(_update_header_account)
	EventBus.error_reported.connect(_on_error_reported)
	account_badge.pressed.connect(func() -> void: navigate_to("accounts"))
	settings_btn.pressed.connect(func() -> void: navigate_to("settings"))
	notif_btn.pressed.connect(func() -> void:
		_alert_count = 0
		notif_btn.text = "Alerts (0)"
		navigate_to("logs")
	)
	get_viewport().size_changed.connect(_update_responsive_layout)


func navigate_to(section_id: String) -> void:
	var target_scene := ""
	for item in NAV_ITEMS:
		if item["id"] == section_id:
			target_scene = item["scene"]
			break
	if target_scene.is_empty():
		return

	AppState.current_section = section_id
	for child in view_slot.get_children():
		child.queue_free()

	var packed := load(target_scene) as PackedScene
	if packed:
		var inst := packed.instantiate()
		inst.set_anchors_preset(Control.PRESET_FULL_RECT)
		view_slot.add_child(inst)

	for id in _nav_buttons.keys():
		var b: Button = _nav_buttons[id]
		b.modulate = Color("#22D3EE") if id == section_id else Color.WHITE


func _update_header_account() -> void:
	if AccountManager.is_authenticated():
		account_badge.text = AccountManager.get_username()
	else:
		account_badge.text = "Sign In (MSA)"


func _update_responsive_layout() -> void:
	var vp_size := get_viewport_rect().size
	var is_compact := vp_size.x < 850
	sidebar_scroll.custom_minimum_size.x = 140 if is_compact else 210


func _on_error_reported(err: Dictionary) -> void:
	_alert_count += 1
	notif_btn.text = "Alerts (%d)" % _alert_count
	toast_label.text = "[%s] %s\n%s" % [err.get("code", "ERR"), err.get("title", ""), err.get("message", "")]
	error_toast.visible = true
	await get_tree().create_timer(4.5).timeout
	if is_instance_valid(error_toast):
		error_toast.visible = false
