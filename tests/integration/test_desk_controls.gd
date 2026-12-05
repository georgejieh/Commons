extends GdUnitTestSuite
## The desk's controls say what they do (ADR 0046): the Sort tile's face is the sort in
## force, through presses, a table built again and a resume.

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value("reduced_motion", false)
	Saves.run_service().delete()


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	await await_idle_frame()
	return table


## The tile's face, its letters and its label for the sort in force.
func _shows(table: TableScreen) -> String:
	var actions: ActionBar = table.actions
	var face: Texture2D = actions.sort.rest_face()
	var banded: bool = face == RoomKit.art(RoomParts.TILE_TURNED)
	var mode: HandView.Sort = table.hand_view.sort_mode
	var letters: String = "pips" if banded else actions.tile_letters(mode)
	return "%s %s" % [letters, actions.sort.text]


func _expected(mode: HandView.Sort) -> String:
	var letters: String = "pips"
	match mode:
		HandView.Sort.RANK:
			letters = tr("sort.tile.rank")
		HandView.Sort.GROUPS:
			letters = tr("sort.tile.groups")
	var named: String = tr("action.sort_by").format({"mode": tr(HandView.SORT_KEYS[mode])})
	return "%s %s" % [letters, named]


func test_the_sort_tile_shows_the_sort_in_force() -> void:
	var table: TableScreen = await _table()
	assert_str(_shows(table)).is_equal(_expected(HandView.Sort.RANK))
	for _press: int in 3:
		table.actions.sort.pressed.emit()
		await await_idle_frame()
		assert_str(_shows(table)).is_equal(_expected(table.hand_view.sort_mode))
	# Built again, as at a new text size, the table keeps the sort and its face.
	table.actions.sort.pressed.emit()
	var kept: HandView.Sort = table.hand_view.sort_mode
	assert_int(kept).is_equal(HandView.Sort.SUIT)
	var built: TableScreen = await _table()
	built.keep_sort(kept)
	await await_idle_frame()
	assert_str(_shows(built)).is_equal(_expected(HandView.Sort.SUIT))
	# Resumed, the table opens sorted by rank, and its tile says so.
	_app.resume_to_screen()
	await await_idle_frame()
	await await_idle_frame()
	var resumed: TableScreen = _app.switcher.current() as TableScreen
	assert_object(resumed).is_not_null()
	assert_str(_shows(resumed)).is_equal(_expected(resumed.hand_view.sort_mode))

