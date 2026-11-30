extends GdUnitTestSuite
## The names SaveService gives the files beside a save, its temporary file, its backup and
## a newer or unreadable file set aside, are spelled once, on SaveService: every other script
## of the game, the screens and the tools that writes such a file reads them from there.

const FOLDERS: Array[String] = ["res://core", "res://game", "res://ui", "res://tools"]
const OWNER: String = "res://game/save/save_service.gd"
const SUFFIXES: Array[String] = [
	SaveService.TEMP_SUFFIX,
	SaveService.BACKUP_SUFFIX,
	SaveService.NEWER_SUFFIX,
	SaveService.UNREADABLE_SUFFIX,
]


func test_no_other_script_spells_a_save_suffix() -> void:
	var offences: PackedStringArray = []
	for path: String in SourceScan.files(FOLDERS, ["gd"]):
		if path != OWNER:
			offences.append_array(_offences(path, SourceScan.read(path)))
	assert_array(offences).override_failure_message("\n".join(offences)).is_empty()


func test_the_scan_catches_a_suffix_spelled_again() -> void:
	var spelled: String = 'const TEMP_SUFFIX: String = "%s"' % SaveService.TEMP_SUFFIX
	assert_array(_offences("res://game/x.gd", spelled)).has_size(1)
	var read: String = "var temp: String = path + SaveService.TEMP_SUFFIX"
	assert_array(_offences("res://game/x.gd", read)).is_empty()
	var said: String = '# A file named "%s" beside it.' % SaveService.BACKUP_SUFFIX
	assert_array(_offences("res://game/x.gd", said)).is_empty()


## Each line of path's code, comments cut, that holds a save suffix as a string literal.
func _offences(path: String, text: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var lines: PackedStringArray = ScriptText.code_of(text).split("\n")
	for index: int in lines.size():
		for suffix: String in SUFFIXES:
			if lines[index].contains('"%s"' % suffix):
				found.append("%s:%d: %s" % [path, index + 1, suffix])
	return found
