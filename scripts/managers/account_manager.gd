extends Node
## Manages Microsoft OAuth 2.0 PKCE accounts and local Offline/LAN profiles.

const OFFLINE_PROFILES_PATH := "user://fxnl_offline_accounts.cfg"


func sign_in_microsoft() -> Dictionary:
	var res := AndroidBridge.authenticate_microsoft()
	if not res.get("ok", false):
		return res
	AppState.append_log("INFO", "AccountManager", "Microsoft OAuth browser flow started. Waiting for redirect callback.")
	return res


func create_offline_account(username: String) -> Dictionary:
	var clean := username.strip_edges()
	var regex := RegEx.new()
	regex.compile("^[A-Za-z0-9_]{3,16}$")
	if regex.search(clean) == null:
		return {
			"ok": false,
			"error_code": "INVALID_USERNAME",
			"error_message": "Username must be 3-16 characters (letters, numbers, underscore only)."
		}

	var hash_hex := ("OfflinePlayer:" + clean).md5_text()
	var uuid := "%s-%s-%s-%s-%s" % [
		hash_hex.substr(0, 8),
		hash_hex.substr(8, 4),
		hash_hex.substr(12, 4),
		hash_hex.substr(16, 4),
		hash_hex.substr(20, 12)
	]

	var profile := {
		"uuid": uuid,
		"username": clean,
		"account_type": "offline",
		"expired": false,
		"offline": true
	}

	var cfg := ConfigFile.new()
	cfg.load(OFFLINE_PROFILES_PATH)
	cfg.set_value("profiles", clean, profile)
	cfg.set_value("active", "username", clean)
	cfg.save(OFFLINE_PROFILES_PATH)

	AppState.active_account = profile
	AppState.append_log("INFO", "AccountManager", "Selected offline local profile: %s" % clean)
	EventBus.account_updated.emit(profile)
	return {"ok": true, "data": profile}


func load_saved_offline_account() -> void:
	if not AppState.active_account.is_empty():
		return
	var cfg := ConfigFile.new()
	if cfg.load(OFFLINE_PROFILES_PATH) != OK:
		return
	var active_name := str(cfg.get_value("active", "username", ""))
	if not active_name.is_empty() and cfg.has_section_key("profiles", active_name):
		var prof = cfg.get_value("profiles", active_name, {})
		if typeof(prof) == TYPE_DICTIONARY and not prof.is_empty():
			AppState.active_account = prof
			EventBus.account_updated.emit(prof)


func sign_out() -> void:
	if AppState.active_account.get("account_type", "msa") == "offline":
		var cfg := ConfigFile.new()
		if cfg.load(OFFLINE_PROFILES_PATH) == OK:
			cfg.set_value("active", "username", "")
			cfg.save(OFFLINE_PROFILES_PATH)
	else:
		AndroidBridge.logout_account()
	AppState.active_account = {}
	EventBus.account_logged_out.emit()


func is_authenticated() -> bool:
	if AppState.active_account.is_empty():
		return false
	if AppState.active_account.get("account_type", "msa") == "offline":
		return not str(AppState.active_account.get("username", "")).is_empty()
	if bool(AppState.active_account.get("expired", true)):
		return false
	return not str(AppState.active_account.get("username", "")).is_empty()


func is_offline() -> bool:
	return str(AppState.active_account.get("account_type", "")) == "offline"


func get_username() -> String:
	return str(AppState.active_account.get("username", "Not Signed In"))
