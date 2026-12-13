class_name CryptoUtils
## SHA-1 and SHA-256 verification utilities for downloaded Minecraft artifacts.


static func verify_file_sha1(file_path: String, expected_sha1: String) -> bool:
	if expected_sha1.is_empty():
		return FileAccess.file_exists(file_path)
	if not FileAccess.file_exists(file_path):
		return false
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA1)
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return false
	while not f.eof_reached():
		var chunk := f.get_buffer(16384)
		if chunk.size() > 0:
			ctx.update(chunk)
	f.close()
	var actual := ctx.finish().hex_encode()
	return actual.to_lower() == expected_sha1.to_lower()
