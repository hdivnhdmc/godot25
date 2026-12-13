class_name ModEntry
## Represents an installed mod JAR (.jar or .jar.disabled) in the mods directory.

var file_name: String = ""
var mod_id: String = ""
var display_name: String = ""
var version: String = ""
var loader: String = "unknown"
var enabled: bool = true
var file_path: String = ""
var warnings: Array[String] = []
