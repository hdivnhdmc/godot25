extends Node
## Asynchronous download queue manager with duplicate prevention, retry, cancellation, and SHA-1 checks.

var tasks: Array[DownloadTask] = []
var _active_requests: Dictionary = {} # task_id -> HTTPRequest
var _timer: Timer = null


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = 0.25
	_timer.autostart = true
	_timer.timeout.connect(_poll_progress)
	add_child(_timer)


func enqueue(file_name: String, url: String, target_path: String, expected_sha1: String = "") -> DownloadTask:
	for existing in tasks:
		if existing.url == url and existing.status in ["QUEUED", "DOWNLOADING"]:
			AppState.append_log("WARN", "DownloadManager", "Duplicate download prevented: %s" % file_name)
			return existing

	var t := DownloadTask.new()
	t.id = "%d_%s" % [Time.get_ticks_msec(), file_name.sha256_text().substr(0, 8)]
	t.file_name = file_name
	t.url = url
	t.target_path = target_path
	t.expected_sha1 = expected_sha1
	t.status = "QUEUED"
	tasks.append(t)
	EventBus.download_queue_updated.emit(tasks)
	_pump_queue()
	return t


func _pump_queue() -> void:
	var max_conc: int = int(SettingsManager.get_value("downloads", "max_concurrency", 3))
	if _active_requests.size() >= max_conc:
		return
	for t in tasks:
		if _active_requests.size() >= max_conc:
			break
		if t.status == "QUEUED":
			_start_task(t)


func _start_task(t: DownloadTask) -> void:
	t.status = "DOWNLOADING"
	t.error_message = ""
	var dir_path := t.target_path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)

	var req := HTTPRequest.new()
	req.download_file = t.target_path
	req.use_threads = true
	req.download_chunk_size = 65536
	req.max_redirects = 10
	req.timeout = 3600.0 # Avoid premature timeout on large JAR/JRE downloads
	add_child(req)
	_active_requests[t.id] = req

	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		_on_task_completed(t, req, result, code)
	)
	var err := req.request(t.url)
	if err != OK:
		_active_requests.erase(t.id)
		req.queue_free()
		t.status = "FAILED"
		t.error_message = "HTTPRequest start failed (%d)" % err
		EventBus.download_queue_updated.emit(tasks)


func _on_task_completed(t: DownloadTask, req: HTTPRequest, result: int, code: int) -> void:
	_active_requests.erase(t.id)
	req.queue_free()
	if t.status == "CANCELLED":
		EventBus.download_queue_updated.emit(tasks)
		_pump_queue()
		return

	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		var auto_retry: bool = bool(SettingsManager.get_value("downloads", "auto_retry", true))
		var max_retries: int = int(SettingsManager.get_value("downloads", "max_retries", 3))
		if auto_retry and t.retries < max_retries:
			t.retries += 1
			t.status = "QUEUED"
			AppState.append_log("WARN", "DownloadManager", "Retrying %s (%d/%d)" % [t.file_name, t.retries, max_retries])
		else:
			t.status = "FAILED"
			t.error_message = "HTTP %d (result %d)" % [code, result]
			ErrorHandler.report("DOWNLOAD_FAILED", "Download Failed", "%s: %s" % [t.file_name, t.error_message], "Tap Retry in Downloads.")
		EventBus.download_queue_updated.emit(tasks)
		_pump_queue()
		return

	if not t.expected_sha1.is_empty() and not CryptoUtils.verify_file_sha1(t.target_path, t.expected_sha1):
		DirAccess.remove_absolute(t.target_path)
		t.status = "FAILED"
		t.error_message = "SHA-1 integrity check failed"
		ErrorHandler.report("SHA1_MISMATCH", "Corrupted Download", t.file_name, "Retry download.")
	else:
		t.status = "COMPLETED"
		t.downloaded_bytes = t.total_bytes
		AppState.append_log("INFO", "DownloadManager", "Completed: %s" % t.file_name)

	EventBus.download_queue_updated.emit(tasks)
	_pump_queue()


func _poll_progress() -> void:
	if _active_requests.is_empty():
		return
	for t in tasks:
		if _active_requests.has(t.id):
			var req: HTTPRequest = _active_requests[t.id]
			var prev := t.downloaded_bytes
			t.downloaded_bytes = req.get_downloaded_bytes()
			t.total_bytes = req.get_body_size()
			t.speed_bps = maxf(0.0, float(t.downloaded_bytes - prev) / 0.25)
	EventBus.download_queue_updated.emit(tasks)


func cancel_task(task_id: String) -> void:
	for t in tasks:
		if t.id == task_id:
			t.status = "CANCELLED"
			if _active_requests.has(task_id):
				var req: HTTPRequest = _active_requests[task_id]
				req.cancel_request()
				_active_requests.erase(task_id)
				req.queue_free()
			EventBus.download_queue_updated.emit(tasks)
			_pump_queue()
			return


func retry_task(task_id: String) -> void:
	for t in tasks:
		if t.id == task_id and t.status in ["FAILED", "CANCELLED"]:
			t.retries = 0
			t.status = "QUEUED"
			t.error_message = ""
			EventBus.download_queue_updated.emit(tasks)
			_pump_queue()
			return
