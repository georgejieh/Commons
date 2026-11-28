extends GdUnitTestSuite
## A tool's report is written whole, into a folder made for it, and the write returns OK;
## a path no file can be written at returns the error, so the tool can exit 1 on it.

static var _dir: String = TestFolder.of("test_tool_files")


func after_test() -> void:
	DirAccess.remove_absolute(_dir + "made/report.md")
	DirAccess.remove_absolute(_dir + "made")
	DirAccess.remove_absolute(_dir + "taken")


func test_a_report_is_written_whole_into_a_new_folder() -> void:
	var path: String = _dir + "made/report.md"
	assert_int(ToolFiles.write(path, "rows\n")).is_equal(OK)
	assert_str(FileAccess.get_file_as_string(path)).is_equal("rows\n")


func test_a_report_that_cannot_be_written_returns_the_error() -> void:
	# A folder stands where the file would go: no file can be opened there.
	var path: String = _dir + "taken"
	DirAccess.make_dir_recursive_absolute(path)
	assert_int(ToolFiles.write(path, "rows\n")).is_not_equal(OK)
	assert_bool(DirAccess.dir_exists_absolute(path)).is_true()
