class_name SaveService
extends RefCounted
## Writes and reads one save file as JSON with a schema version. A write goes to a
## temporary file first and is renamed into place, and the save it replaces is kept as
## a backup, so a crash at any point leaves one whole save. An older save is brought up
## to date one version at a time by the registered migrations, then checked by the
## validator, so a file that parses but lost its shape counts as damaged. Run saves and
## the profile save are separate files with their own services.
##
## From the version that seals (ADR 0022), every write carries a keyed checksum beside
## schema_version, over the data and any extras (SaveSeal), and is read back and checked
## before it replaces the save. A file from before that version has none and is not an
## offence. A file at or past it whose seal is missing or wrong still loads when its shape
## is valid; the load says so, and the service remembers it until it is taken.
##
## A save a newer build wrote is not damaged, only beyond this build (ADR 0037). It is
## never deleted or written over: before this build writes over its path, its backup or
## its temporary file, or deletes it, it is moved aside beside it, under NEWER_SUFFIX, and
## a write whose move fails is refused. A save file this build cannot read, cut off or
## failing the validator, is kept the same way under UNREADABLE_SUFFIX, so a person or a
## later build can still recover it; a whole backup is replaced as before. Each file has
## one fate: whole (sealed or not, tampered or not), newer, or unreadable, in that order.

## The run save's current schema version.
const SCHEMA_VERSION: int = 21
## The first run save schema that carries a seal.
const SEALED_FROM: int = 17
## Where the run save is kept.
const RUN_PATH: String = "user://run.json"
## Where the profile save is kept.
const PROFILE_PATH: String = "user://profile.json"
## The suffix of the backup that holds the save a write replaced.
const BACKUP_SUFFIX: String = ".bak"
## The suffix of the temporary file a save is written to before it is renamed into place.
const TEMP_SUFFIX: String = ".tmp"
## The string key of the notice that a save was restored from its backup.
const RESTORED_KEY: String = "save.restored_from_backup"
## The string key of the notice that neither a save nor its backup could be read.
const UNREADABLE_KEY: String = "save.unreadable"
## The string key of the notice that a save is from a newer version.
const NEWER_KEY: String = "save.newer_version"
## What a save from a newer version is renamed to, beside it: one a path, the latest.
const NEWER_SUFFIX: String = ".newer_version"
## What a save file this build cannot read is renamed to, beside it: one a path, the
## latest.
const UNREADABLE_SUFFIX: String = ".unreadable"
## The key a save holds its seal under, beside schema_version.
const SEAL_KEY: String = "seal"
## The key a save holds its extras under.
const EXTRA_KEY: String = "extra"

## Files that belong to this save and go with it when it is deleted.
var companions: Array[String] = []

var _path: String
## From version to the function that turns a save of that version into the next.
var _migrations: Dictionary[int, Callable]
var _version: int
## Takes the migrated data and returns true when it is whole.
var _validator: Callable
var _sealed_from: int
## The seal its values make, for the last file a load found whose seal was missing or
## wrong, until taken; empty while none was.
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


## A run save, migrated by RunRecordMigrations and checked by RunRecordCheck. The private
## ledger beside it goes with it.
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
		# Names a saved run by its surnames as they read in the string table.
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


## The path of the save file.
func path() -> String:
	return _path


## The path of the backup beside the save.
func backup_path() -> String:
	return _path + BACKUP_SUFFIX


## Full precision keeps every number the writer can keep; exact values travel as text.
## extras are kept beside the data, under the same seal. A failure is logged.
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
		# The backup is replaced only by a whole main file, never by a damaged one, which
		# leaves it the only good save.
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


## The main file, or else its backup. A newer version's file is reported as that, and
## when the backup loads in its place the notice says so too.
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


## When a load since the last call found a file whose seal was missing or wrong, the seal
## its values make, which names it; empty when none was. Forgets it.
func take_tampered() -> String:
	var found: String = _tampered
	_tampered = ""
	return found


## The extras the main file keeps beside its data, as it is on disk now, or none when it
## is missing or damaged.
func kept_extras() -> Dictionary:
	var parsed: Variant = _parse(_path)
	if parsed == null:
		return {}
	var whole: Dictionary = parsed
	var extras: Variant = whole.get(EXTRA_KEY, {})
	return extras if extras is Dictionary else {}


## Removes the save, its backup and its companions. A file from a newer version, or a
## save or backup this build cannot read, is moved aside instead, or left where it is when
## it cannot be.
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


## Writes the file and reads it back. The seal is made over the values as JSON reads the
## very text written: the seal is the last key in sorted order, so it is spliced onto the
## end of that text and every other byte stays as it was sealed. A file that does not read
## back as the text written is a failed write, so the save it would replace is kept.
func _write(file_path: String, data: Dictionary, extras: Dictionary) -> Error:
	var wrapper: Dictionary = {"schema_version": _version, "data": data}
	if not extras.is_empty():
		wrapper[EXTRA_KEY] = extras
	var text: String = JSON.stringify(wrapper, "", true, true)
	var sealed: bool = _version >= _sealed_from
	if sealed:
		var parsed: Variant = JSON.parse_string(text)
		# Text JSON cannot read back would load as damaged anyway; the save it would
		# replace is kept.
		if not parsed is Dictionary:
			return ERR_INVALID_DATA
		var seal: String = _seal_of(parsed)
		text = text.left(text.length() - 1) + ',"%s":"%s"}' % [SEAL_KEY, seal]
	var stored: Error = _store(file_path, text)
	if stored != OK or not sealed:
		return stored
	# The same text reads as the same values, so it holds the seal it was given.
	return OK if FileAccess.get_file_as_string(file_path) == text else ERR_FILE_CORRUPT


func _store(file_path: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored: bool = file.store_string(text)
	file.close()
	return OK if stored else ERR_FILE_CANT_WRITE


## What a load found: the data, the extras beside it, and whether the seal of whole, the
## file it came from, failed.
func _loaded(
	status: SaveLoad.Status, data: Variant, whole: Dictionary, key: String = ""
) -> SaveLoad:
	var result: SaveLoad = SaveLoad.new(status, data, key)
	var extras: Variant = whole.get(EXTRA_KEY, {})
	result.extras = extras if extras is Dictionary else {}
	var version: int = int(whole["schema_version"])
	if version >= _sealed_from and not _seal_holds(whole):
		result.tampered = true
		result.seal = _seal_of(whole)
		_tampered = result.seal
	return result


## True when a parsed save's seal is the one its values make.
func _seal_holds(whole: Dictionary) -> bool:
	var seal: Variant = whole.get(SEAL_KEY)
	return SaveSeal.is_shaped(seal) and seal == _seal_of(whole)


func _seal_of(whole: Dictionary) -> String:
	var extras: Variant = whole.get(EXTRA_KEY, {})
	return SaveSeal.of(int(whole["schema_version"]), whole["data"], extras)


## The file as JSON when it parses to a save's shape, or null.
func _parse(file_path: String) -> Variant:
	if not FileAccess.file_exists(file_path):
		return null
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		return null
	var whole: Dictionary = json.data
	if not whole.get("schema_version") is float or not whole.get("data") is Dictionary:
		return null
	return whole


## True for a parsed save that a newer build wrote.
func _is_newer(whole: Variant) -> bool:
	if whole == null:
		return false
	var parsed: Dictionary = whole
	return int(parsed["schema_version"]) > _version


## Moves a file from a newer version aside, so nothing this build does can touch it, and
## logs the move. Any other file is left as it is.
func _keep_if_newer(file_path: String) -> Error:
	return _set_aside(file_path, NEWER_SUFFIX) if _is_newer(_parse(file_path)) else OK


## Moves a file that is there and is not a whole save aside: a newer version's, or one
## this build cannot read. A whole file, or none, is left as it is.
func _keep_unless_whole(file_path: String) -> Error:
	var parsed: Variant = _parse(file_path)
	if _is_newer(parsed):
		return _set_aside(file_path, NEWER_SUFFIX)
	if FileAccess.file_exists(file_path) and _data_of(parsed) == null:
		return _set_aside(file_path, UNREADABLE_SUFFIX)
	return OK


## Renames the file to its aside name under suffix, over an older aside of the same name,
## and logs the move.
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


## The migrated data of a parsed save, or null when there is none or it is damaged or
## too new. An older save is migrated on a copy, so the parsed values its seal was made
## over stay as they were read.
func _data_of(whole: Variant) -> Variant:
	if whole == null:
		return null
	var parsed: Dictionary = whole
	var version: int = int(parsed["schema_version"])
	var data: Dictionary = parsed["data"]
	if version < _version:
		data = data.duplicate(true)
	var migrated: Variant = _migrate(data, version)
	if migrated == null or (_validator.is_valid() and not _validator.call(migrated)):
		return null
	return migrated


## Brings data up to this version, or returns null when it is newer or a step is missing.
func _migrate(data: Dictionary, version: int) -> Variant:
	if version > _version:
		return null
	while version < _version:
		if not _migrations.has(version):
			return null
		data = _migrations[version].call(data)
		version += 1
	return data
