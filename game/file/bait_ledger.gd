class_name BaitLedger
extends RefCounted
## Text file beside the run save holding the household's coupons, rewritten with each run
## save. The save records the number written and the previous one, so a ledger holding any
## other whole number can be detected as altered. A missing or unreadable ledger is ignored,
## as is any ledger before the run's first save or beside a save that records no number.

## File name of the ledger beside the game's own run save.
const FILE_NAME: String = "private_ledger.txt"
## Save extras key for the number the ledger was written with.
const NUMBER_KEY: String = "ledger"
## Save extras key for the number the ledger held before that write.
const BEFORE_KEY: String = "ledger_before"
## No number: nothing written yet, or nothing found.
const NONE: int = -1

var _path: String
# Numbers the ledger may hold, per the last save; _fresh is true until a save exists to
# check the ledger against.
var _accepted: Array[int] = []
var _fresh: bool = true
var _pending: int = NONE


func _init(save_path: String) -> void:
	_path = path_for(save_path)


## Returns the ledger path for `save_path`: private_ledger.txt for the game's own run.json,
## else a name prefixed with the save's, so two saves in one folder never share a ledger.
static func path_for(save_path: String) -> String:
	var base: String = save_path.get_file().get_basename()
	var name: String = FILE_NAME if base == "run" else "%s_%s" % [base, FILE_NAME]
	return save_path.get_base_dir().path_join(name)


## Returns the extras to store in the save about to be written: `coupons` and the number
## the ledger holds now.
func extras(coupons: int) -> Dictionary:
	return {NUMBER_KEY: coupons, BEFORE_KEY: _read()}


## Records the numbers a loaded save kept. A save read from its backup, or one with no
## numbers, accepts any ledger until the next write.
func remember(loaded: SaveLoad) -> void:
	forget()
	if loaded == null or loaded.status != SaveLoad.Status.OK:
		return
	_accepted = _numbers(loaded.extras)
	_fresh = _accepted.is_empty()


## Resets for a new run: accepts any ledger until the first write.
func forget() -> void:
	_accepted.clear()
	_fresh = true
	_pending = NONE


## Reads the ledger. A number the last save recorded passes. Any other is checked against
## the save on disk, which another controller may have written since; if that save does not
## hold it either, it is kept until take() returns it.
func peek(saves: SaveService) -> void:
	if _fresh:
		return
	var number: int = _read()
	if number == NONE or _accepted.has(number):
		return
	var held: Array[int] = _numbers(saves.kept_extras())
	if held.is_empty():
		return
	_accepted = held
	if not held.has(number):
		_pending = number


## Accepts `number` as a valid ledger value from now on.
func accept(number: int) -> void:
	if not _accepted.has(number):
		_accepted.append(number)


## Returns the unrecorded number found by peek(), or NONE, and clears it.
func take() -> int:
	var found: int = _pending
	_pending = NONE
	return found


## Returns the numbers the ledger may currently hold.
func accepted() -> Array[int]:
	return _accepted.duplicate()


## Writes `coupons` into the ledger through a temporary file, after the save that records
## them. `previous` is the number the save recorded as the ledger's earlier one. Returns
## the write's error, which is logged; the ledger then keeps `previous`, which is accepted.
func write(coupons: int, previous: int) -> Error:
	_fresh = false
	_accepted.clear()
	_accepted.append(coupons)
	if previous != NONE and previous != coupons:
		_accepted.append(previous)
	var written: Error = _replace(coupons)
	if written != OK:
		GameLog.save_failed(_path, written)
	return written


func _replace(coupons: int) -> Error:
	# Written to a temporary file and renamed into place, like every saved file.
	var temp: String = _path + SaveService.TEMP_SUFFIX
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored: bool = file.store_string("%d\n" % coupons)
	file.close()
	if not stored:
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	return DirAccess.rename_absolute(temp, _path)


# The whole numbers a save recorded for the ledger.
static func _numbers(saved: Dictionary) -> Array[int]:
	var found: Array[int] = []
	for key: String in [NUMBER_KEY, BEFORE_KEY]:
		var number: Variant = saved.get(key)
		if ProfileData.is_count(number):
			found.append(int(number))
	return found


# The ledger's number, or NONE when it is missing or not a whole number.
func _read() -> int:
	if not FileAccess.file_exists(_path):
		return NONE
	var line: String = FileAccess.get_file_as_string(_path).strip_edges()
	if not line.is_valid_int():
		return NONE
	var number: int = line.to_int()
	return number if number >= 0 else NONE
