extends GdUnitTestSuite
## ADR 0037: a file the game cannot read is kept, as a newer one is. A main file that is
## there and does not read as a save, cut off or failing its validator, is moved aside to
## UNREADABLE_SUFFIX by the write that takes its place, and an unreadable backup by the
## write that would remove it; a whole backup is still replaced. A move that cannot happen
## refuses the write. delete() keeps an unreadable file the same way. A file whose seal
## fails is a tampered save, not an unreadable one, and a newer one stays newer: each file
## gets one fate. It holds for the run save and the profile.

const VERSION: int = 5

static var _dir: String = TestFolder.of("test_unreadable_saves")
static var _path: String = _dir + "save.json"


class Lines:
	extends Logger
	var said: Array[String] = []

	func _log_message(message: String, _error: bool) -> void:
		if message.begins_with(GameLog.PREFIX):
			said.append(message.strip_edges())


var _service: SaveService
var _lines: Lines


func before_test() -> void:
	_service = SaveService.new(_path, {}, VERSION, _has_turn)
	_clear()
	_lines = Lines.new()
	OS.add_logger(_lines)


func after_test() -> void:
	OS.remove_logger(_lines)
	_clear()


## Removes every file and folder the tests made, asides included, which delete() keeps.
func _clear() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	for folder: String in DirAccess.get_directories_at(_dir):
		for file: String in DirAccess.get_files_at(_dir + folder):
			DirAccess.remove_absolute(_dir.path_join(folder).path_join(file))
		DirAccess.remove_absolute(_dir + folder)
	for file: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir + file)


static func _has_turn(data: Dictionary) -> bool:
	return data.get("turn") is float


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _turn(path: String) -> int:
	return int(JSON.parse_string(_text(path))["data"]["turn"])


func _aside(path: String) -> String:
	return path + SaveService.UNREADABLE_SUFFIX


func _said(part: String) -> bool:
	for line: String in _lines.said:
		if line.contains(part):
			return true
	return false


## Writes a save of this version whose data fails the validator.
func _misshapen(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": VERSION, "data": {"turn": "two"}}))
	file.close()


func test_a_cut_off_main_file_is_kept_aside_and_the_backup_is_left_whole() -> void:
	_service.save({"turn": 1})
	_service.save({"turn": 2})
	SaveDamage.cut(_path)
	var cut: String = _text(_path)
	var backup: String = _text(_service.backup_path())
	var loaded: SaveLoad = _service.load_save()
	assert_int(loaded.status).is_equal(SaveLoad.Status.RESTORED_FROM_BACKUP)
	assert_int(int(loaded.data["turn"])).is_equal(1)
	assert_int(_service.save({"turn": 3})).is_equal(OK)
	assert_str(_text(_aside(_path))).is_equal(cut)
	assert_str(_text(_service.backup_path())).is_equal(backup)
	assert_int(_turn(_path)).is_equal(3)
	assert_bool(_said("save.json could not be read and was moved aside")).is_true()


func test_two_cut_off_files_are_both_kept_through_the_writes_that_replace_them() -> void:
	_service.save({"turn": 1})
	_service.save({"turn": 2})
	SaveDamage.cut(_path)
	SaveDamage.cut(_service.backup_path())
	var main_cut: String = _text(_path)
	var backup_cut: String = _text(_service.backup_path())
	assert_int(_service.load_save().status).is_equal(SaveLoad.Status.UNREADABLE)
	assert_int(_service.save({"turn": 3})).is_equal(OK)
	assert_str(_text(_aside(_path))).is_equal(main_cut)
	assert_str(_text(_service.backup_path())).is_equal(backup_cut)
	assert_int(_service.save({"turn": 4})).is_equal(OK)
	assert_str(_text(_aside(_service.backup_path()))).is_equal(backup_cut)
	assert_str(_text(_aside(_path))).is_equal(main_cut)
	assert_int(_turn(_service.backup_path())).is_equal(3)
	assert_int(_turn(_path)).is_equal(4)


func test_a_file_that_fails_its_validator_is_kept_as_a_cut_off_one_is() -> void:
	_service.save({"turn": 1})
	_service.save({"turn": 2})
	_misshapen(_path)
	var misshapen: String = _text(_path)
	assert_int(_service.load_save().status).is_equal(SaveLoad.Status.RESTORED_FROM_BACKUP)
	assert_int(_service.save({"turn": 2})).is_equal(OK)
	assert_str(_text(_aside(_path))).is_equal(misshapen)


func test_a_whole_older_backup_is_still_replaced() -> void:
	_service.save({"turn": 1})
	_service.save({"turn": 2})
	_service.save({"turn": 3})
	assert_int(_turn(_service.backup_path())).is_equal(2)
	assert_bool(FileAccess.file_exists(_aside(_service.backup_path()))).is_false()
	assert_bool(FileAccess.file_exists(_aside(_path))).is_false()


func test_a_write_whose_move_aside_fails_is_refused_and_the_file_stays() -> void:
	_service.save({"turn": 1})
	SaveDamage.cut(_path)
	var cut: String = _text(_path)
	# A folder that holds a file where the aside would go: the rename cannot happen.
	DirAccess.make_dir_recursive_absolute(_aside(_path))
	FileAccess.open(_aside(_path).path_join("held"), FileAccess.WRITE).store_string("x")
	assert_int(_service.save({"turn": 2})).is_not_equal(OK)
	assert_str(_text(_path)).is_equal(cut)


func test_delete_keeps_an_unreadable_file_and_removes_a_whole_one() -> void:
	_service.save({"turn": 1})
	_service.save({"turn": 2})
	SaveDamage.cut(_service.backup_path())
	var cut: String = _text(_service.backup_path())
	_service.delete()
	assert_bool(FileAccess.file_exists(_path)).is_false()
	assert_bool(FileAccess.file_exists(_aside(_path))).is_false()
	assert_bool(FileAccess.file_exists(_service.backup_path())).is_false()
	assert_str(_text(_aside(_service.backup_path()))).is_equal(cut)


func test_each_file_gets_one_fate() -> void:
	# A hand-edited sealed save is tampered: it still loads and is replaced as a whole one.
	var sealed: SaveService = SaveService.new(_path, {}, VERSION, _has_turn, VERSION)
	sealed.save({"turn": 1})
	var whole: Dictionary = JSON.parse_string(_text(_path))
	whole["data"]["turn"] = 9.0
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(whole))
	file.close()
	var loaded: SaveLoad = sealed.load_save()
	assert_int(loaded.status).is_equal(SaveLoad.Status.OK)
	assert_bool(loaded.tampered).is_true()
	assert_int(sealed.save({"turn": 2})).is_equal(OK)
	assert_bool(FileAccess.file_exists(_aside(_path))).is_false()
	assert_int(_turn(sealed.backup_path())).is_equal(9)
	# A newer one is newer, not unreadable, even when its data would fail this validator.
	var newer: String = SaveDamage.newer(_path)
	assert_int(sealed.save({"turn": 3})).is_equal(OK)
	assert_str(_text(_path + SaveService.NEWER_SUFFIX)).is_equal(newer)
	assert_bool(FileAccess.file_exists(_aside(_path))).is_false()


func test_the_run_save_and_the_profile_keep_an_unreadable_file() -> void:
	var run: SaveService = SaveService.for_run(_dir + "run.json")
	SaveDamage.cut(run.path())
	var cut_run: String = _text(run.path())
	var record: RunRecord = RunRecord.new()
	record.mark(RunState.new(7))
	assert_int(run.save(record.to_dict())).is_equal(OK)
	assert_str(_text(_aside(run.path()))).is_equal(cut_run)
	var profile: SaveService = Profile.service(_dir + "profile.json")
	SaveDamage.cut(profile.path())
	var cut_profile: String = _text(profile.path())
	assert_int(ProfileSeen.mark(profile, ProfileSeen.TUTORIAL)).is_equal(OK)
	assert_str(_text(_aside(profile.path()))).is_equal(cut_profile)
	assert_bool(ProfileSeen.has(profile, ProfileSeen.TUTORIAL)).is_true()
