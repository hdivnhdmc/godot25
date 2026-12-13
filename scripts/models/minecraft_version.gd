class_name MinecraftVersion
## Data model representing a Minecraft version entry from Mojang's version manifest.

var id: String = ""
var type: String = "release" # release | snapshot | old_beta | old_alpha
var url: String = ""
var release_time: String = ""
var sha1: String = ""
var installed: bool = false
var loader: String = "Vanilla"
var estimated_size_bytes: int = 0


static func from_manifest_dict(d: Dictionary, installed_ids: Array) -> MinecraftVersion:
	var m := MinecraftVersion.new()
	m.id = str(d.get("id", ""))
	m.type = str(d.get("type", "release"))
	m.url = str(d.get("url", ""))
	m.release_time = str(d.get("releaseTime", ""))
	m.sha1 = str(d.get("sha1", ""))
	m.installed = installed_ids.has(m.id)
	return m
