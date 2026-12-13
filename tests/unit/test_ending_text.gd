extends GdUnitTestSuite
## The endings' text in the string table uses straight apostrophes.

const TABLE: String = "res://data/strings/strings.csv"


func _table() -> Dictionary[String, String]:
	var rows: Dictionary[String, String] = {}
	var file: FileAccess = FileAccess.open(TABLE, FileAccess.READ)
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2:
			rows[row[0]] = row[1]
	return rows


func test_the_table_uses_straight_apostrophes() -> void:
	var table: Dictionary[String, String] = _table()
	for key: String in Endings.keys():
		assert_bool(table[key].contains("’")).override_failure_message(key).is_false()
