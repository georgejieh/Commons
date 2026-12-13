class_name SaveDamage
extends RefCounted
## Writes damaged save files for tests: one cut off part-way and one from a later version.

## Schema version no build has reached, for a run save or profile.
const FAR_AHEAD: int = 1000


## Writes the start of a save to `path`, cut off as an interrupted write would leave it, so
## it does not parse.
static func cut(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"schema_version": 1, "data": {')
	file.close()


## Writes a save from a later game version to `path`. It parses but this build cannot read
## it. Returns the text written.
static func newer(path: String) -> String:
	var text: String = JSON.stringify({"schema_version": FAR_AHEAD, "data": {"later": true}})
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return text
