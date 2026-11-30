extends GdUnitTestSuite
## The title's controls as things in its poster (ADR 0044): every control the title had is
## there and leads where it says; the cloth answers the hand except where it is held and
## takes a press only on itself; a board's focus is on its own shape; the keys and the pad
## reach everything; and the page is left down the road, once.

const SEED: int = 5311
const PAGE: TitlePage = TitlePoster.PAGE

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	get_tree().root.size = ClipCheck.SIZES[0]
	Settings.set_value("reduced_motion", true)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	ArtStages.stage_override = -1
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show() -> TitleScreen:
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## A profile with a run saved and the arrival behind it: the fullest title.
func _full() -> void:
	_app.new_run(SEED)
	ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)


func _words(title: TitleScreen) -> Array[String]:
	var read: Array[String] = []
	for board: SignBoard in title.boards():
		read.append(board.text)
	return read


func _served(screen_id: String) -> void:
	var served: Callable = func() -> bool: return _app.switcher.current_id() == screen_id
	await TestWait.until(self, served, screen_id)


func test_a_fresh_profile_has_the_cloth_and_five_boards() -> void:
	var title: TitleScreen = await _show()
	assert_str(title.cloth().text).is_equal(tr("title.new_run"))
	(
		assert_array(_words(title))
		. is_equal(
			[
				tr("title.collection"),
				tr("title.history"),
				tr("title.settings"),
				tr("title.credits"),
				tr("title.quit"),
			]
		)
	)
	assert_object(title.replay_button()).is_null()
	assert_str(title.word().text).is_equal(tr("game.title"))
	assert_str(title.line().text).is_equal(tr("title.subtitle"))
	assert_bool(title.cloth().has_focus()).is_true()


func test_a_saved_run_and_a_played_arrival_each_nail_a_board() -> void:
	_full()
	var title: TitleScreen = await _show()
	(
		assert_array(_words(title))
		. is_equal(
			[
				tr("title.continue"),
				tr("title.collection"),
				tr("title.history"),
				tr("title.replay_arrival"),
				tr("title.settings"),
				tr("title.credits"),
				tr("title.quit"),
			]
		)
	)
	assert_object(title.replay_button()).is_same(title.boards()[3])


func test_every_control_leads_where_it_says() -> void:
	for pair: Array in [
		["title.new_run", ScreenId.RUN_SETUP],
		["title.collection", ScreenId.COLLECTION],
		["title.history", ScreenId.VILLAGE_HISTORY],
		["title.settings", ScreenId.SETTINGS],
		["title.credits", ScreenId.CREDITS],
	]:
		var title: TitleScreen = await _show()
		TestInput.press(self, title, tr(pair[0]))
		await await_idle_frame()
		assert_str(_app.switcher.current_id()).is_equal(pair[1])
		assert_bool(_app.back()).override_failure_message(pair[0]).is_true()
		assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)


func test_continue_resumes_the_saved_run() -> void:
	_full()
	var title: TitleScreen = await _show()
	TestInput.press(self, title, tr("title.continue"))
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_not_equal(ScreenId.TITLE)
	assert_bool(_app.controller.has_run()).is_true()


## Focused, the cloth swells where nothing holds it and not at all at a fist; pressed, or
## let go, it is slack again exactly.
func test_the_cloth_swells_under_the_hand_except_where_it_is_held() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	var poster: TitlePoster = title.poster()
	assert_bool(cloth.has_focus()).is_true()
	assert_float(cloth.swollen()).is_equal(1.0)
	var swollen: PackedVector2Array = cloth.outline_on_screen()
	title.boards()[0].grab_focus()
	await await_idle_frame()
	assert_float(cloth.swollen()).is_equal(0.0)
	var slack: PackedVector2Array = cloth.outline_on_screen()
	var most: float = 0.0
	for index: int in slack.size():
		var moved: float = swollen[index].distance_to(slack[index])
		most = maxf(most, moved)
		assert_float(slack[index].distance_to(poster.on_screen(PAGE.cloth[index]))).is_less(0.01)
		for held: Vector2 in PAGE.cloth_held:
			if PAGE.cloth[index].distance_to(held) <= PAGE.swell_reach.x:
				assert_float(moved).override_failure_message("point %d" % index).is_equal(0.0)
	assert_float(most).is_between(PAGE.swell * 0.8, PAGE.swell * poster.zoom() + 0.01)
	# It swells up and down only, so its free side never laps over the arm beside it.
	for index: int in slack.size():
		assert_float(swollen[index].x).is_equal_approx(slack[index].x, 0.01)
	# Held down it falls slack, though it has the focus still.
	cloth.grab_focus()
	assert_float(cloth.swollen()).is_equal(1.0)
	await _mouse(poster.on_screen(PAGE.cloth_middle), true)
	assert_bool(cloth.is_pressed()).is_true()
	assert_bool(cloth.has_focus()).is_true()
	assert_float(cloth.swollen()).is_equal(0.0)


## The focus's gold edge runs along the cloth's edge in the three stretches no hand holds,
## and comes no nearer a hand than the cloth is held still.
func test_the_cloths_focus_edge_stops_at_the_hands() -> void:
	var title: TitleScreen = await _show()
	var poster: TitlePoster = title.poster()
	var runs: Array[PackedVector2Array] = title.cloth().free_edges_on_screen()
	assert_int(runs.size()).is_equal(PAGE.cloth_held.size())
	var points: int = 0
	for run: PackedVector2Array in runs:
		assert_int(run.size()).is_greater(1)
		points += run.size()
		for point: Vector2 in run:
			for held: Vector2 in PAGE.cloth_held:
				var away: float = point.distance_to(poster.on_screen(held))
				assert_float(away).is_greater(PAGE.swell_reach.x * poster.zoom() - 1.0)
	# Most of the edge is free: the hands take a few points each.
	assert_float(float(points)).is_greater(PAGE.cloth.size() * 0.5)


func test_a_press_counts_on_the_cloth_and_not_in_the_corners_of_its_box() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	# Under the cloth's free corner, inside its box, there is only sky.
	var sky: Vector2 = title.poster().on_screen(Vector2(990.0, 660.0))
	assert_bool(cloth.get_global_rect().has_point(sky)).is_true()
	await _click(sky)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	await _click(title.poster().on_screen(PAGE.cloth_middle))
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.RUN_SETUP)


## Clicks the left button at a place on the canvas, as a mouse does.
func _click(at: Vector2) -> void:
	await _mouse(at, true)
	await _mouse(at, false)


## Presses the left button at a place on the canvas, or lets it go there.
func _mouse(at: Vector2, down: bool) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.position = get_viewport().get_canvas_transform() * at
	click.global_position = click.position
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	TestInput.push(self, click)
	await await_idle_frame()


## A board turns on its nails toward the hand and stays turned while the pointer or the
## focus is on it, its point lifted, and hangs level again when both have gone.
func test_a_board_stays_turned_while_the_hand_is_on_it() -> void:
	var title: TitleScreen = await _show()
	var boards: Array[SignBoard] = title.boards()
	var turned: float = -deg_to_rad(PAGE.plank_swing)
	assert_float(boards[1].rotation).is_equal(0.0)
	await TestInput.point_at(self, boards[1])
	assert_bool(boards[1].shows_turned()).is_true()
	assert_float(boards[1].rotation).is_equal_approx(turned, 0.0001)
	assert_float(boards[0].rotation).is_equal(0.0)
	# Its point has lifted, and it is drawn over the boards beside it.
	var tip: Vector2 = boards[1].get_global_transform() * Vector2(boards[1].size.x, 0.0)
	assert_float(tip.y).is_less(boards[1].global_position.y - 3.0)
	assert_int(boards[1].z_index).is_greater(boards[0].z_index)
	await TestInput.point_at(self, title.cloth())
	assert_float(boards[1].rotation).is_equal(0.0)
	boards[2].grab_focus()
	assert_float(boards[2].rotation).is_equal_approx(turned, 0.0001)
	title.cloth().grab_focus()
	assert_float(boards[2].rotation).is_equal(0.0)
	assert_int(boards[2].z_index).is_equal(boards[0].z_index)


func test_a_board_shows_its_focus_on_its_own_arrow_shape() -> void:
	var title: TitleScreen = await _show()
	var board: SignBoard = title.boards()[0]
	var shape: PackedVector2Array = board.outline()
	assert_int(shape.size()).is_equal(5)
	assert_vector(shape[2]).is_equal(Vector2(1.0, 0.5))
	# The point starts where the clear wood ends.
	assert_float(shape[1].x * board.size.x).is_equal_approx(board.clear_wood().end.x, 0.01)
	var edge: PackedVector2Array = RoomEdge.line(Rect2(Vector2.ZERO, board.size), shape)
	var grown: Rect2 = Rect2(edge[0], Vector2.ZERO)
	for point: Vector2 in edge:
		grown = grown.expand(point)
	assert_float(grown.position.y).is_less(0.0)
	assert_float(grown.end.x).is_greater(board.size.x)


## The keys go from the cloth to the post, down it and back, and a pad's cross the same.
func test_the_keys_and_the_pad_reach_every_control() -> void:
	_full()
	var title: TitleScreen = await _show()
	var boards: Array[SignBoard] = title.boards()
	assert_bool(title.cloth().has_focus()).is_true()
	await TestInput.tap_key(self, KEY_RIGHT)
	assert_bool(boards[0].has_focus()).is_true()
	for index: int in range(1, boards.size()):
		await TestInput.tap_key(self, KEY_DOWN)
		assert_bool(boards[index].has_focus()).override_failure_message(str(index)).is_true()
	await TestInput.tap_key(self, KEY_DOWN)
	assert_bool(boards[-1].has_focus()).is_true()
	await TestInput.tap_pad(self, JOY_BUTTON_DPAD_UP)
	assert_bool(boards[-2].has_focus()).is_true()
	await TestInput.tap_pad(self, JOY_BUTTON_DPAD_LEFT)
	assert_bool(title.cloth().has_focus()).is_true()
	await TestInput.tap_pad(self, JOY_BUTTON_DPAD_DOWN)
	assert_bool(boards[0].has_focus()).is_true()
	await TestInput.tap_key(self, KEY_UP)
	assert_bool(title.cloth().has_focus()).is_true()
	await TestInput.tap_key(self, KEY_ENTER)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.RUN_SETUP)


## With motion on, a press leaves down the road: the page is still the title while the
## light fills it, a second press of another control changes nothing, and the screen the
## first asked for is served.
func test_the_page_is_left_down_the_road_once() -> void:
	Settings.set_value("reduced_motion", false)
	var title: TitleScreen = await _show()
	TestInput.press(self, title, tr("title.collection"))
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	var leaving: Array[Node] = title.find_children("*", "RoomLeaving", false, false)
	assert_int(leaving.size()).is_equal(1)
	assert_vector(title.pivot_offset).is_equal_approx(
		title.poster().on_screen(PAGE.way_out), Vector2(0.01, 0.01)
	)
	TestInput.press(self, title, tr("title.history"))
	await await_idle_frame()
	assert_int(title.find_children("*", "RoomLeaving", false, false).size()).is_equal(1)
	await _served(ScreenId.COLLECTION)
