extends GdUnitTestSuite
## ToolFiles writes a tool's report or picture whole into a newly made folder and returns
## OK; when the file cannot be written it returns the error, so the tool can exit 1.

static var _dir: String = TestFolder.of("test_tool_files")


func after_test() -> void:
	DirAccess.remove_absolute(_dir + "made/report.md")
	DirAccess.remove_absolute(_dir + "made/picture.png")
	DirAccess.remove_absolute(_dir + "made")
	DirAccess.remove_absolute(_dir + "taken")


func test_a_report_is_written_whole_into_a_new_folder() -> void:
	var path: String = _dir + "made/report.md"
	assert_int(ToolFiles.write(path, "rows\n")).is_equal(OK)
	assert_str(FileAccess.get_file_as_string(path)).is_equal("rows\n")


func test_a_report_that_cannot_be_written_returns_the_error() -> void:
	# A folder occupies the file's path, so the file cannot be opened.
	var path: String = _dir + "taken"
	DirAccess.make_dir_recursive_absolute(path)
	assert_int(ToolFiles.write(path, "rows\n")).is_not_equal(OK)
	assert_bool(DirAccess.dir_exists_absolute(path)).is_true()


## Only the success case is tested: a failed save raises an engine error, which the engine
## prints as a fault.
func test_a_picture_is_saved_into_a_new_folder() -> void:
	var image: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	var path: String = _dir + "made/picture.png"
	assert_int(ToolFiles.save_png(image, path)).is_equal(OK)
	assert_bool(FileAccess.file_exists(path)).is_true()
