class_name SaveDamage
extends RefCounted
## Save files gone wrong, written where a save service reads them: one cut off part-way,
## and one a later version of the game wrote.

## A schema no build of the game has reached, for the run save or the profile.
const FAR_AHEAD: int = 1000


## Writes at path the start of a save, cut off as a write that stopped would leave it: it
## does not parse.
static func cut(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"schema_version": 1, "data": {')
	file.close()


## Writes at path a save from a later version of the game, which parses and which this
## build cannot read. Returns the text written.
static func newer(path: String) -> String:
	var text: String = JSON.stringify({"schema_version": FAR_AHEAD, "data": {"later": true}})
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return text
