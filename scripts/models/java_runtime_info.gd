class_name JavaRuntimeInfo
## Data model representing an installed or available Java runtime.

var id: String = ""
var name: String = ""
var java_version: String = ""
var major_version: int = 0
var architecture: String = ""
var path: String = ""
var status: String = "UNKNOWN"
var selected: bool = false


static func from_dict(d: Dictionary) -> JavaRuntimeInfo:
	var r := JavaRuntimeInfo.new()
	r.id = str(d.get("id", ""))
	r.name = str(d.get("name", r.id))
	r.java_version = str(d.get("java_version", "unknown"))
	r.major_version = int(d.get("major_version", 0))
	r.architecture = str(d.get("architecture", "arm64-v8a"))
	r.path = str(d.get("path", ""))
	r.status = str(d.get("status", "UNKNOWN"))
	r.selected = bool(d.get("selected", false))
	return r
