class_name SessionFile
extends RefCounted
## Marks that a copy of the game is open: a file with the start time and the time of the
## last write, rewritten at every beat and removed on close. A file left unwritten past the
## stale limit means a copy that did not close. Only the copy that began the file removes
## it. Times are seconds of the system clock, passed in by the caller.

## Result of look(): no file, a file unwritten for too long, or one still being written.
enum Found { NONE, STALE, LIVE }

## Path of the session file.
const PATH: String = "user://session.json"
## Key of the time the copy started.
const STARTED_KEY: String = "started"
## Key of the time the copy last wrote the file.
const BEAT_KEY: String = "beat"

var _path: String
var _params: SessionParams
var _started: float = 0.0
var _mine: bool = false


func _init(params: SessionParams, file_path: String = PATH) -> void:
	_params = params
	_path = file_path


## Path of the session file, for tests.
func path() -> String:
	return _path


## Whether, at time `now`, there is no copy, a copy that stopped or one still writing. An
## unreadable file counts as stale (cut off when its copy stopped). A beat later than `now`,
## as after the clock was set back, counts as live.
func look(now: float) -> Found:
	if not FileAccess.file_exists(_path):
		return Found.NONE
	# Parsed without logging an error: a cut-off file is expected here.
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return Found.STALE
	var contents: Dictionary = json.data
	if not contents.get(BEAT_KEY) is float:
		return Found.STALE
	var last_beat: float = contents[BEAT_KEY]
	return Found.STALE if now - last_beat > _params.stale_after() else Found.LIVE


## Marks this copy as open at `now`: writes the file, which this copy then owns.
func begin(now: float) -> Error:
	_started = now
	_mine = true
	return beat(now)


## Rewrites the file with `now` as the latest beat. It writes a temporary file and renames
## it, so a crash mid-write leaves the previous beat instead of a cut-off file.
func beat(now: float) -> Error:
	var temp: String = _path + SaveService.TEMP_SUFFIX
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored: bool = file.store_string(JSON.stringify({STARTED_KEY: _started, BEAT_KEY: now}))
	file.close()
	if not stored:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temp, _path)


## Closes this copy and removes the file. A copy that never began leaves the file alone.
func end() -> void:
	if _mine and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	_mine = false


## True while this copy owns the file (begun and not ended), for tests.
func is_mine() -> bool:
	return _mine
