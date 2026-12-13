extends GdUnitTestSuite
## tools/perf_budget.gd run headless with tiny samples in its own process: the report has
## every headless row, every windowed row is NOT MEASURED (there is no window), and save and
## load times are NOT MEASURED because two repetitions are too few. The villager rows are
## measured when the native library is loaded. It exits 1 exactly when a measured row misses.

const HEADLESS_ROWS: Array[String] = [
	"Hand classification",
	"Legal moves, 20-card hand",
	"Bot decision, Easy",
	"Bot decision, Medium",
	"Bot decision, Hard",
	"Save file size",
	"Resume time",
	"Static memory, run loaded (headless)",
	"Resident memory, run loaded (headless)",
]
## Rows of a villager's decision through the native ranking.
const VILLAGER_ROWS: Array[String] = [
	"Villager decision, Expert",
	"Villager decision, Hard with a liking",
]
## Rows the tiny run times fewer than PerfLimits.MIN_SAVE_REPS times, so they are NOT MEASURED.
const TIME_ROWS: Array[String] = ["Save time", "Load time"]
const WINDOWED_ROWS: Array[String] = [
	"Startup to title",
	"Frame time during play",
	"Nodes made during a round",
	"Resident memory, table open",
]
const TINY: PackedStringArray = [
	"--hands",
	"100",
	"--movegen-hands",
	"20",
	"--bot-deals",
	"1",
	"--villager-deals",
	"1",
	"--save-sets",
	"1",
	"--save-reps",
	"2",
]

static var _report: String = TestFolder.of("test_perf_budget") + "report.md"


func after_test() -> void:
	DirAccess.remove_absolute(_report)


func _run(extra: PackedStringArray) -> int:
	var arguments: PackedStringArray = [
		"--headless",
		"--path",
		ProjectSettings.globalize_path("res://"),
		"--script",
		"res://tools/perf_budget.gd",
		"--",
	]
	arguments.append_array(TINY)
	arguments.append_array(extra)
	arguments.append_array(["--out", _report])
	# OS.execute has no timeout; tools/test.sh bounds the whole run.
	return OS.execute(OS.get_executable_path(), arguments)


func _row(text: String, row_name: String) -> String:
	for line: String in text.split("\n"):
		if line.begins_with("| %s |" % row_name):
			return line
	return ""


func test_the_headless_report_has_every_row_and_the_exit_code_follows_the_misses() -> void:
	var code: int = _run(PackedStringArray(["--windowed-rows"]))
	var text: String = FileAccess.get_file_as_string(_report)
	assert_str(text).contains("# Performance budget")
	assert_str(text).contains("- Godot: ")
	for row_name: String in HEADLESS_ROWS:
		var line: String = _row(text, row_name)
		assert_str(line).override_failure_message("no row %s" % row_name).is_not_empty()
		assert_str(line).override_failure_message(line).not_contains("NOT MEASURED")
	for row_name: String in VILLAGER_ROWS:
		var line: String = _row(text, row_name)
		assert_str(line).override_failure_message("no row %s" % row_name).is_not_empty()
		if PlayRanker.new().has_library():
			assert_str(line).override_failure_message(line).not_contains("NOT MEASURED")
		else:
			assert_str(line).contains("no native library")
	for row_name: String in TIME_ROWS:
		assert_str(_row(text, row_name)).contains("| NOT MEASURED |")
		assert_str(_row(text, row_name)).contains("fewer than the %d" % PerfLimits.MIN_SAVE_REPS)
	for row_name: String in WINDOWED_ROWS:
		assert_str(_row(text, row_name)).contains("| NOT MEASURED |")
		assert_str(_row(text, row_name)).contains("needs a window")
	var missed: bool = text.contains("| MISS |")
	assert_int(code).is_equal(1 if missed else 0)
