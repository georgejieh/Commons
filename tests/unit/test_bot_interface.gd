extends GdUnitTestSuite
## The bot interface, its budget, and what it keeps out of release builds.

const SCANNED_FOLDERS: PackedStringArray = ["res://core/", "res://game/", "res://ui/"]
const EXPORT_PRESETS: String = "res://export_presets.cfg"
const BOT_FOLDER: String = "res://core/bots/"
## Files in core/bots/ that outside callers may use: the interface and types passed or read,
## and the ranking a caller fills from the native search and chooses from.
const PUBLIC_FILES: PackedStringArray = [
	"bot.gd",
	"bot_budget.gd",
	"bot_config.gd",
	"bot_play.gd",
	"bot_position.gd",
	"bot_rationale.gd",
	"bot_table.gd",
	"play_choice.gd",
	"play_ranking.gd",
]

var _now: int = 0


func _clock() -> int:
	return _now


func _script_files(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			found.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		found.append_array(_script_files(folder.path_join(child)))
	return found


func _private_bot_classes() -> PackedStringArray:
	var names: PackedStringArray = []
	for path: String in _script_files(BOT_FOLDER):
		if path.get_file() in PUBLIC_FILES:
			continue
		var script: GDScript = load(path)
		names.append(script.get_global_name())
	return names


func test_a_budget_expires_on_its_clock() -> void:
	var budget: BotBudget = BotBudget.new(100, _clock)
	assert_bool(budget.is_expired()).is_false()
	_now = 99
	assert_bool(budget.is_expired()).is_false()
	_now = 100
	assert_bool(budget.is_expired()).is_true()


func test_a_budget_with_no_clock_never_expires() -> void:
	assert_bool(BotBudget.new(1).is_expired()).is_false()
	assert_bool(BotBudget.unlimited().is_expired()).is_false()


func test_only_the_interface_is_used_outside_the_bots_folder() -> void:
	var private_names: PackedStringArray = _private_bot_classes()
	for folder: String in SCANNED_FOLDERS:
		for path: String in _script_files(folder):
			if path.begins_with(BOT_FOLDER):
				continue
			var code: String = ScriptText.code_of(FileAccess.get_file_as_string(path))
			for member: String in private_names:
				# Match whole names in code only, so unrelated words and comments do not match.
				var named: RegEx = RegEx.create_from_string("\\b%s\\b" % member)
				(
					assert_object(named.search(code))
					. override_failure_message("%s reaches %s" % [path, member])
					. is_null()
				)


func test_exports_leave_out_the_tools() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load(EXPORT_PRESETS)).is_equal(OK)
	for section: String in presets.get_sections():
		if section.ends_with(".options"):
			continue
		var filter: String = presets.get_value(section, "exclude_filter")
		assert_bool(filter.split(",").has("tools/*")).is_true()
