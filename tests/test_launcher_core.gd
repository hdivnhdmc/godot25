extends Node
## Automated GDScript unit tests for FXNL core utilities and compatibility rules.


func run_all() -> Dictionary:
	var passed := 0
	var failed := 0

	if FormatUtils.format_bytes(1536) == "1.5 KB":
		passed += 1
	else:
		failed += 1

	if FormatUtils.compare_semver("1.21.4", "1.20.5") > 0:
		passed += 1
	else:
		failed += 1

	if JavaRuntimeManager.required_java_for_mc("1.16.5") == 8:
		passed += 1
	else:
		failed += 1

	if JavaRuntimeManager.required_java_for_mc("1.20.1") == 17:
		passed += 1
	else:
		failed += 1

	if JavaRuntimeManager.required_java_for_mc("1.21.4") == 21:
		passed += 1
	else:
		failed += 1

	return {"passed": passed, "failed": failed}
