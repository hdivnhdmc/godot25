class_name MojangApiService
## Fetches official Minecraft: Java Edition version manifests from Mojang Piston Meta.

const MANIFEST_URL := "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json"


static func fetch_manifest(parent: Node, callback: Callable) -> void:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	parent.add_child(req)
	req.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
			callback.call(false, {}, "Failed to fetch Mojang manifest (HTTP %d, result %d)" % [response_code, result])
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("versions"):
			callback.call(false, {}, "Invalid version_manifest_v2.json format")
			return
		callback.call(true, parsed, "")
	)
	var err := req.request(MANIFEST_URL)
	if err != OK:
		req.queue_free()
		callback.call(false, {}, "HTTPRequest start failed (code %d)" % err)
