class_name McAccount
## Data model for an authenticated Microsoft / Minecraft account (never stores raw tokens in GDScript).

var uuid: String = ""
var username: String = ""
var account_type: String = "msa"
var expires_at: int = 0
var expired: bool = true


static func from_dict(d: Dictionary) -> McAccount:
	var a := McAccount.new()
	a.uuid = str(d.get("uuid", ""))
	a.username = str(d.get("username", ""))
	a.account_type = str(d.get("account_type", "msa"))
	a.expires_at = int(d.get("expires_at", 0))
	a.expired = bool(d.get("expired", true))
	return a
