class_name LoaderApiService
## Queries official mod loader metadata APIs (Fabric, Quilt, Forge, NeoForge).

const FABRIC_META_URL := "https://meta.fabricmc.net/v2/versions/loader/%s"
const QUILT_META_URL := "https://meta.quiltmc.org/v3/versions/loader/%s"
const NEOFORGE_META_URL := "https://maven.neoforged.net/api/maven/versions/releases/net/neoforged/neoforge"
const FORGE_PROMOS_URL := "https://files.minecraftforge.net/net/minecraftforge/forge/promotions_slim.json"


static func fetch_fabric_loaders(parent: Node, mc_version: String, callback: Callable) -> void:
	_fetch_json(parent, FABRIC_META_URL % mc_version, callback)


static func fetch_quilt_loaders(parent: Node, mc_version: String, callback: Callable) -> void:
	_fetch_json(parent, QUILT_META_URL % mc_version, callback)


static func fetch_forge_promos(parent: Node, callback: Callable) -> void:
	_fetch_json(parent, FORGE_PROMOS_URL, callback)


static func fetch_neoforge_versions(parent: Node, callback: Callable) -> void:
	_fetch_json(parent, NEOFORGE_META_URL, callback)


static func _fetch_json(parent: Node, url: String, callback: Callable) -> void:
	var req := HTTPRequest.new()
	req.timeout = 12.0
	parent.add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			callback.call(false, null, "Loader API error (HTTP %d)" % code)
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if parsed == null:
			callback.call(false, null, "Invalid JSON from loader API")
			return
		callback.call(true, parsed, "")
	)
	var err := req.request(url)
	if err != OK:
		req.queue_free()
		callback.call(false, null, "Failed starting HTTP request (%d)" % err)
