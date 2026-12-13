class_name FormatUtils
## Formatting helpers for sizes, speeds, and version comparisons.


static func format_bytes(bytes: int) -> String:
	if bytes < 1024:
		return "%d B" % bytes
	var kb := bytes / 1024.0
	if kb < 1024.0:
		return "%.1f KB" % kb
	var mb := kb / 1024.0
	if mb < 1024.0:
		return "%.1f MB" % mb
	return "%.2f GB" % (mb / 1024.0)


static func format_mb(mb: int) -> String:
	if mb >= 1024:
		return "%.1f GB" % (mb / 1024.0)
	return "%d MB" % mb


static func compare_semver(a: String, b: String) -> int:
	var pa := a.split(".")
	var pb := b.split(".")
	var max_len := maxi(pa.size(), pb.size())
	for i in range(max_len):
		var va := int(pa[i]) if i < pa.size() and pa[i].is_valid_int() else 0
		var vb := int(pb[i]) if i < pb.size() and pb[i].is_valid_int() else 0
		if va < vb:
			return -1
		if va > vb:
			return 1
	return 0
