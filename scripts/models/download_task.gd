class_name DownloadTask
## Represents an asynchronous download item in the DownloadManager queue.

var id: String = ""
var file_name: String = ""
var url: String = ""
var target_path: String = ""
var expected_sha1: String = ""
var total_bytes: int = 0
var downloaded_bytes: int = 0
var speed_bps: float = 0.0
var status: String = "QUEUED" # QUEUED | DOWNLOADING | COMPLETED | FAILED | CANCELLED
var error_message: String = ""
var retries: int = 0
