extends GdUnitTestSuite
## A tool's report or picture is written whole, into a folder made for it, and the write
## returns OK; a report no file can be written for returns the error, so the tool can
## exit 1 on it.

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
	# A folder stands where the file would go: no file can be opened there.
	var path: String = _dir + "taken"
	DirAccess.make_dir_recursive_absolute(path)
	assert_int(ToolFiles.write(path, "rows\n")).is_not_equal(OK)
	assert_bool(DirAccess.dir_exists_absolute(path)).is_true()


## Its failure is the engine's own error, which the engine prints as a fault, so only the
## saved picture is tried here.
func test_a_picture_is_saved_into_a_new_folder() -> void:
	var image: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	var path: String = _dir + "made/picture.png"
	assert_int(ToolFiles.save_png(image, path)).is_equal(OK)
	assert_bool(FileAccess.file_exists(path)).is_true()
