extends GdUnitTestSuite
## The tutorial's text: every step's lines exist in the string table, and no slip holds more
## than two sentences.

const TABLE: String = "res://data/strings/strings.csv"
const MOST_SENTENCES: int = 2


func _table() -> Dictionary[String, String]:
	var rows: Dictionary[String, String] = {}
	var file: FileAccess = FileAccess.open(TABLE, FileAccess.READ)
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2:
			rows[row[0]] = row[1]
	return rows


func test_every_step_names_lines_the_table_holds() -> void:
	var table: Dictionary[String, String] = _table()
	for step: TutorialStep in RunTutorial.SCRIPT.steps:
		assert_bool(table.has(step.prompt_key)).override_failure_message(step.id).is_true()
		if not step.then_key.is_empty():
			assert_bool(table.has(step.then_key)).override_failure_message(step.id).is_true()
	for key: String in ["tutorial.begin", "tutorial.skip.confirm", "tip.got_it"]:
		assert_bool(table.has(key)).is_true()


func test_no_slip_holds_more_than_two_sentences() -> void:
	var ends: RegEx = RegEx.create_from_string("[.?!](\\s|$)")
	for key: String in _table():
		if not (key.begins_with("tutorial.step.") or key.begins_with("tip.")):
			continue
		var line: String = _table()[key]
		var sentences: int = ends.search_all(line).size()
		assert_int(sentences).override_failure_message(key).is_less_equal(MOST_SENTENCES)
