extends Node
## Centralized structured error handler with recovery suggestions and diagnostic logging.


func report(code: String, title: String, message: String, recovery_action: String = "") -> Dictionary:
	var err := {
		"code": code,
		"title": title,
		"message": message,
		"recovery_action": recovery_action,
		"timestamp": Time.get_datetime_string_from_system(false, true)
	}
	AppState.append_log("ERROR", code, "%s — %s" % [title, message])
	EventBus.error_reported.emit(err)
	return err


func unwrap_bridge_result(raw_json: String, context: String) -> Dictionary:
	var parsed = JSON.parse_string(raw_json)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {
			"ok": false,
			"error_code": "BRIDGE_PARSE_ERROR",
			"error_message": "Invalid JSON returned from native bridge (%s)" % context
		}
	if not parsed.get("ok", false):
		report(
			str(parsed.get("error_code", "NATIVE_ERROR")),
			"Native Operation Failed (%s)" % context,
			str(parsed.get("error_message", "Unknown native error")),
			"Check Logs & Diagnostics for full details."
		)
	return parsed
