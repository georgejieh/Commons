class_name SaveService
extends RefCounted
## Reads and writes one JSON save file with a schema version and a keyed seal (SaveSeal).
## Writes go to a temporary file, are read back and checked, then renamed into place; the
## replaced save becomes a backup. Old saves are migrated and validated on load. A save from
## a newer build, or one this build cannot read, is moved aside (NEWER_SUFFIX,
## UNREADABLE_SUFFIX) and never deleted or overwritten.

## Current schema version of the run save.
const SCHEMA_VERSION: int = 21
## First run save schema version that carries a seal.
const SEALED_FROM: int = 17
## Path of the run save.
const RUN_PATH: String = "user://run.json"
## Path of the profile save.
const PROFILE_PATH: String = "user://profile.json"
## Suffix of the backup holding the save a write replaced.
const BACKUP_SUFFIX: String = ".bak"
## Suffix of the temporary file a save is written to before it is renamed into place.
const TEMP_SUFFIX: String = ".tmp"
## String key of the notice that a save was restored from its backup.
const RESTORED_KEY: String = "save.restored_from_backup"
## String key of the notice that neither a save nor its backup could be read.
const UNREADABLE_KEY: String = "save.unreadable"
## String key of the notice that a save is from a newer version.
const NEWER_KEY: String = "save.newer_version"
## Suffix a newer version's save is renamed to; an existing file of that name is replaced.
const NEWER_SUFFIX: String = ".newer_version"
## Suffix an unreadable save file is renamed to; an existing file of that name is replaced.
const UNREADABLE_SUFFIX: String = ".unreadable"
## Key under which a save holds its seal, beside schema_version.
const SEAL_KEY: String = "seal"
## Key under which a save holds its extras.
const EXTRA_KEY: String = "extra"

## Files that belong to this save and are deleted with it.
var companions: Array[String] = []

var _path: String
## Maps a schema version to the function that migrates a save of that version to the next.
var _migrations: Dictionary[int, Callable]
var _version: int
## Takes the migrated data and returns true when it is valid.
var _validator: Callable
var _sealed_from: int
## The seal computed from the values of the last loaded file whose seal was missing or
## wrong, until taken; empty if none.
var _tampered: String = ""


func _init(
	file_path: String = RUN_PATH,
	migrations: Dictionary[int, Callable] = {},
	version: int = SCHEMA_VERSION,
	validator: Callable = Callable(),
	sealed_from: int = SEALED_FROM
) -> void:
	_path = file_path
	_migrations = migrations
	_version = version
	_validator = validator
	_sealed_from = sealed_from


## A service for a run save, migrated by RunRecordMigrations and validated by
## RunRecordCheck. The private ledger beside it is deleted with it.
static func for_run(file_path: String = RUN_PATH) -> SaveService:
	var migrations: Dictionary[int, Callable] = {
		1: RunRecordMigrations.migrate_from_1,
		2: RunRecordMigrations.migrate_from_2,
		3: RunRecordMigrations.migrate_from_3,
		4: RunRecordMigrations.migrate_from_4,
		5: RunRecordMigrations.migrate_from_5,
		6: RunRecordMigrations.migrate_from_6,
		7: RunRecordMigrations.migrate_from_7,
		8: RunRecordMigrations.migrate_from_8,
		9: RunRecordMigrations.migrate_from_9,
		10: RunRecordMigrations.migrate_from_10,
		11: RunRecordMigrations.migrate_from_11,
		12: RunRecordMigrations.migrate_from_12,
		13: RunRecordMigrations.migrate_from_13,
		# Resolves saved surnames through their string-table text.
		14: RunRecordMigrations.migrate_from_14.bind(Surnames.texts()),
		15: RunRecordMigrations.migrate_from_15,
		16: RunRecordMigrations.migrate_from_16,
		17: RunRecordMigrations.migrate_from_17,
		18: RunRecordMigrations.migrate_from_18,
		19: RunRecordMigrations.migrate_from_19,
		20: RunRecordMigrations.migrate_from_20,
	}
	var service: SaveService = SaveService.new(
		file_path, migrations, SCHEMA_VERSION, RunRecordCheck.is_valid
	)
	service.companions.append(BaitLedger.path_for(file_path))
	return service


## Path of the save file.
func path() -> String:
	return _path


## Path of the backup file.
func backup_path() -> String:
	return _path + BACKUP_SUFFIX


## Writes `data` and `extras` under one seal, with numbers at full precision, and returns
## the error code. A failure is logged.
func save(data: Dictionary, extras: Dictionary = {}) -> Error:
	var result: Error = _replace(data, extras)
	if result != OK:
		GameLog.save_failed(_path, result)
	return result


func _replace(data: Dictionary, extras: Dictionary) -> Error:
	var temp: String = _path + TEMP_SUFFIX
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	# A newer build that stopped before its rename left its temporary file whole.
	var moved: Error = _keep_if_newer(temp)
	if moved != OK:
		return moved
	var written: Error = _write(temp, data, extras)
	if written != OK:
		return written
	if _data_of(_parse(_path)) != null:
		# Only a valid main file replaces the backup; a damaged one must not, since the
		# backup is then the only good save.
		var kept: Error = _keep_unless_whole(backup_path())
		if kept != OK:
			return kept
		if FileAccess.file_exists(backup_path()):
			DirAccess.remove_absolute(backup_path())
		kept = DirAccess.rename_absolute(_path, backup_path())
		if kept != OK:
			return kept
	else:
		var aside: Error = _keep_unless_whole(_path)
		if aside != OK:
			return aside
	return DirAccess.rename_absolute(temp, _path)


## Loads the main file, or else its backup. A newer version's file is reported as such, and
## the notice says so too when the backup loads in its place.
func load_save() -> SaveLoad:
	var main: Variant = _parse(_path)
	var data: Variant = _data_of(main)
	if data != null:
		return _loaded(SaveLoad.Status.OK, data, main)
	var backup: Variant = _parse(backup_path())
	var newer: bool = _is_newer(main) or _is_newer(backup)
	if newer:
		GameLog.load_found_newer(_path)
	data = _data_of(backup)
	if data != null:
		GameLog.load_fell_back(_path)
		var key: String = NEWER_KEY if newer else RESTORED_KEY
		return _loaded(SaveLoad.Status.RESTORED_FROM_BACKUP, data, backup, key)
	if newer:
		return SaveLoad.new(SaveLoad.Status.NEWER_VERSION, {}, NEWER_KEY)
	if not FileAccess.file_exists(_path) and not FileAccess.file_exists(backup_path()):
		return SaveLoad.new(SaveLoad.Status.MISSING)
	GameLog.load_failed(_path)
	return SaveLoad.new(SaveLoad.Status.UNREADABLE, {}, UNREADABLE_KEY)


## Returns the seal computed from the values of a file loaded since the last call whose seal
## was missing or wrong, or "" if none, and clears it.
func take_tampered() -> String:
	var found: String = _tampered
	_tampered = ""
	return found


## The extras stored in the main file on disk, or empty if it is missing or damaged.
func kept_extras() -> Dictionary:
	var parsed: Variant = _parse(_path)
	if parsed == null:
		return {}
	var save_file: Dictionary = parsed
	var extras: Variant = save_file.get(EXTRA_KEY, {})
	return extras if extras is Dictionary else {}


## Removes the save, its backup and its companions. A newer version's file, or one this
## build cannot read, is moved aside instead, or left in place if that fails.
func delete() -> void:
	for file_path: String in [_path, backup_path()]:
		if _keep_unless_whole(file_path) == OK and FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	var temp: String = _path + TEMP_SUFFIX
	if _keep_if_newer(temp) == OK and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	for companion: String in companions:
		if FileAccess.file_exists(companion):
			DirAccess.remove_absolute(companion)


## Writes the file and reads it back. The seal is computed over the parsed values of the
## text and, being the last key in sorted order, appended to the end of that text. A file
## that does not read back as the text written is a failed write.
func _write(file_path: String, data: Dictionary, extras: Dictionary) -> Error:
	var wrapper: Dictionary = {"schema_version": _version, "data": data}
	if not extras.is_empty():
		wrapper[EXTRA_KEY] = extras
	var text: String = JSON.stringify(wrapper, "", true, true)
	var is_sealed: bool = _version >= _sealed_from
	if is_sealed:
		var parsed: Variant = JSON.parse_string(text)
		# Text JSON cannot read back would load as damaged anyway, so refuse the write and
		# keep the existing save.
		if not parsed is Dictionary:
			return ERR_INVALID_DATA
		var seal: String = _seal_of(parsed)
		text = text.left(text.length() - 1) + ',"%s":"%s"}' % [SEAL_KEY, seal]
	var stored: Error = _store(file_path, text)
	if stored != OK or not is_sealed:
		return stored
	# Identical text parses to identical values, so the file still matches its seal.
	return OK if FileAccess.get_file_as_string(file_path) == text else ERR_FILE_CORRUPT


func _store(file_path: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored: bool = file.store_string(text)
	file.close()
	return OK if stored else ERR_FILE_CANT_WRITE


## Builds a SaveLoad from `save_file`, the parsed file the data came from, and flags a
## failed seal.
func _loaded(
	status: SaveLoad.Status, data: Variant, save_file: Dictionary, key: String = ""
) -> SaveLoad:
	var result: SaveLoad = SaveLoad.new(status, data, key)
	var extras: Variant = save_file.get(EXTRA_KEY, {})
	result.extras = extras if extras is Dictionary else {}
	var version: int = int(save_file["schema_version"])
	if version >= _sealed_from and not _seal_holds(save_file):
		result.tampered = true
		result.seal = _seal_of(save_file)
		_tampered = result.seal
	return result


## True when a parsed save's stored seal matches the seal computed from its values.
func _seal_holds(save_file: Dictionary) -> bool:
	var seal: Variant = save_file.get(SEAL_KEY)
	return SaveSeal.is_shaped(seal) and seal == _seal_of(save_file)


func _seal_of(save_file: Dictionary) -> String:
	var extras: Variant = save_file.get(EXTRA_KEY, {})
	return SaveSeal.of(int(save_file["schema_version"]), save_file["data"], extras)


## The file parsed as JSON if it has a save's shape, else null.
func _parse(file_path: String) -> Variant:
	if not FileAccess.file_exists(file_path):
		return null
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		return null
	var save_file: Dictionary = json.data
	if not save_file.get("schema_version") is float or not save_file.get("data") is Dictionary:
		return null
	return save_file


## True for a parsed save that a newer build wrote.
func _is_newer(save_file: Variant) -> bool:
	if save_file == null:
		return false
	var parsed: Dictionary = save_file
	return int(parsed["schema_version"]) > _version


## Moves a newer version's file aside and logs the move, so this build never touches it.
## Any other file is left alone.
func _keep_if_newer(file_path: String) -> Error:
	return _set_aside(file_path, NEWER_SUFFIX) if _is_newer(_parse(file_path)) else OK


## Moves an existing file that is not a valid save aside: a newer version's, or one this
## build cannot read. A valid or missing file is left alone.
func _keep_unless_whole(file_path: String) -> Error:
	var parsed: Variant = _parse(file_path)
	if _is_newer(parsed):
		return _set_aside(file_path, NEWER_SUFFIX)
	if FileAccess.file_exists(file_path) and _data_of(parsed) == null:
		return _set_aside(file_path, UNREADABLE_SUFFIX)
	return OK


## Renames the file to `file_path + suffix`, replacing an older file of that name, and logs
## the move.
func _set_aside(file_path: String, suffix: String) -> Error:
	var aside: String = file_path + suffix
	var moved: Error = DirAccess.rename_absolute(file_path, aside)
	if moved != OK:
		return moved
	if suffix == NEWER_SUFFIX:
		GameLog.save_set_aside(file_path, aside)
	else:
		GameLog.save_kept_unreadable(file_path, aside)
	return OK


## The migrated data of a parsed save, or null if there is none, it is damaged or it is
## too new. An older save is migrated on a copy, so the parsed values stay unchanged for
## the seal check.
func _data_of(save_file: Variant) -> Variant:
	if save_file == null:
		return null
	var parsed: Dictionary = save_file
	var version: int = int(parsed["schema_version"])
	var data: Dictionary = parsed["data"]
	if version < _version:
		data = data.duplicate(true)
	var migrated: Variant = _migrate(data, version)
	if migrated == null or (_validator.is_valid() and not _validator.call(migrated)):
		return null
	return migrated


## Migrates `data` up to this version, or returns null if it is newer or a step is missing.
func _migrate(data: Dictionary, version: int) -> Variant:
	if version > _version:
		return null
	while version < _version:
		if not _migrations.has(version):
			return null
		data = _migrations[version].call(data)
		version += 1
	return data
