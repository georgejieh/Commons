extends GdUnitTestSuite
## The desk's controls say what they do (ADR 0046): the Sort tile's face is the sort in
## force, through presses and a table built again; a control with the focus glows even
## when its command is refused; a refused command's words still read on their label; the
## prompt's slip keeps even room round its words.

## The label's paper as it renders under the lamp at stage 0 (cloud frame
## 48_table_focus_play, playtest/table-2).
const PLATE: Color = Color8(232, 192, 127)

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


func test_a_refused_control_with_the_focus_glows() -> void:
	var table: TableScreen = await _table()
	var play: PropButton = table.actions.play
	table.hand_view.get_viewport().gui_release_focus()
	_app.hand.clear()
	await await_idle_frame()
	assert_bool(play.disabled).is_true()
	play.grab_focus()
	await await_idle_frame()
	assert_bool(play.glow().lit()).is_true()
	# The hand alone on a refused control does not light it.
	play.release_focus()
	await await_idle_frame()
	assert_bool(play.glow().lit()).is_false()


func test_a_refused_word_reads_on_its_label() -> void:
	var table: TableScreen = await _table()
	for button: PropButton in [table.actions.play, table.actions.pass_turn, table.actions.sort]:
		var inked: Color = button.get_theme_color("font_color")
		var refused: Color = button.get_theme_color("font_disabled_color")
		var ready_ratio: float = _contrast(PLATE.blend(inked), PLATE)
		var refused_ratio: float = _contrast(PLATE.blend(refused), PLATE)
		assert_float(refused_ratio).override_failure_message(button.text).is_greater_equal(4.5)
		assert_float(refused_ratio).is_less_equal(ready_ratio * 0.6)


static func _contrast(one: Color, other: Color) -> float:
	var first: float = one.srgb_to_linear().get_luminance()
	var second: float = other.srgb_to_linear().get_luminance()
	var lighter: float = maxf(first, second)
	var darker: float = minf(first, second)
	return (lighter + 0.05) / (darker + 0.05)


func test_the_prompts_slip_keeps_even_room_round_its_words() -> void:
	var lines: Array[String] = [
		"Pass.",
		"Wang holds the landlord seat.",
		"Wang holds the landlord seat. Grabbing it adds 3 Resentment.",
	]
	for level: int in [0, TextSize.count() - 1]:
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = await _table()
		var actions: ActionBar = table.actions
		for line: String in lines:
			actions.say(line)
			await await_idle_frame()
			var where: String = "size %d, %s" % [level, line]
			var slip: Rect2 = actions.slip_rect()
			var reading: Label = actions.reading
			var box: Rect2 = reading.get_global_rect()
			var font: Font = reading.get_theme_font("font")
			var px: int = reading.get_theme_font_size("font_size")
			var edge: Vector4 = TableDesk.DESK.prompt_edge
			var caps: float = box.position.y + WordBox.cap_drop(font, px) - slip.position.y
			assert_float(caps - edge.y).override_failure_message(where).is_equal_approx(12.0, 1.0)
			var count: int = reading.get_line_count()
			var spacing: float = reading.get_theme_constant("line_spacing")
			var words: float = count * font.get_height(px) + (count - 1) * spacing
			var baseline: float = box.position.y + words - font.get_descent(px)
			var under: float = slip.end.y - edge.w - baseline
			assert_float(under).override_failure_message(where).is_equal_approx(12.0, 1.0)
			assert_float(box.position.x - slip.position.x - edge.x).is_equal_approx(14.0, 0.5)
			assert_float(slip.end.x - edge.z - box.end.x).is_equal_approx(14.0, 0.5)
			assert_bool(count >= 1 and count <= 3).override_failure_message(where).is_true()
