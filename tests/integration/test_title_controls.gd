extends GdUnitTestSuite
## The title's controls as things in its poster (ADR 0044): every control the title had is
## there and leads where it says; the cloth answers the hand except where it is held and
## takes a press only on itself; one thing is lit at a time, by a glow in its own shape;
## the keys and the pad reach everything; and the page is left down the road, once, with
## nothing lit.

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


## Lit, the cloth has a glow behind it in its own shape, out at each hand that holds it,
## and where an arm lies along its edge, and whole along the stretches between them, so no
## light lies over a fist.
func test_the_cloths_glow_is_out_at_each_hand() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	assert_bool(cloth.glow().lit()).is_true()
	assert_bool(cloth.glow().show_behind_parent).is_true()
	var shows: PackedFloat32Array = cloth.free_of_hands()
	assert_int(shows.size()).is_equal(PAGE.cloth.size())
	var whole: int = 0
	for index: int in shows.size():
		var near: float = INF
		for held: Vector2 in PAGE.cloth_held + PAGE.cloth_arms:
			near = minf(near, PAGE.cloth[index].distance_to(held))
		var said: String = "point %d, %.0f px from a hand" % [index, near]
		if near <= PAGE.glow_hand.x:
			assert_float(shows[index]).override_failure_message(said).is_equal(0.0)
		elif near >= PAGE.glow_hand.y:
			assert_float(shows[index]).override_failure_message(said).is_equal(1.0)
			whole += 1
	# Every hand puts out a point of the glow or more, and most of the edge keeps it.
	for held: Vector2 in PAGE.cloth_held:
		var nearest: int = 0
		for index: int in PAGE.cloth.size():
			if PAGE.cloth[index].distance_to(held) < PAGE.cloth[nearest].distance_to(held):
				nearest = index
		assert_float(shows[nearest]).override_failure_message(str(held)).is_equal(0.0)
	assert_float(float(whole)).is_greater(PAGE.cloth.size() * 0.25)


## One thing is lit at a time: the pointer takes the focus with it, so the cloth is dark
## while the hand is on a board, what is lit is what a key would press, and every glow is
## in the page's own light.
func test_one_thing_is_lit_at_a_time() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	var boards: Array[SignBoard] = title.boards()
	assert_bool(cloth.glow().lit()).is_true()
	for board: SignBoard in boards:
		assert_bool(board.glow().lit()).override_failure_message(board.text).is_false()
		assert_object(board.glow().material).is_same(cloth.glow().material)
	var light: ShaderMaterial = cloth.glow().material as ShaderMaterial
	assert_object(light.shader).is_same(RoomGlow.SHADER)
	assert_bool(light.get_shader_parameter("glow") == PAGE.glow_color).is_true()
	await TestInput.point_at(self, boards[1])
	assert_bool(boards[1].has_focus()).is_true()
	assert_bool(boards[1].glow().lit()).is_true()
	assert_bool(cloth.glow().lit()).is_false()
	assert_float(cloth.swollen()).is_equal(0.0)
	await TestInput.point_at(self, cloth)
	assert_bool(cloth.has_focus()).is_true()
	assert_bool(cloth.glow().lit()).is_true()
	assert_float(cloth.swollen()).is_equal(1.0)
	assert_bool(boards[1].glow().lit()).is_false()
	# The pointer gone to bare sky, the last thing it was on stays lit, and only that.
	await _move(Vector2(8.0, 8.0))
	assert_bool(cloth.glow().lit()).is_true()
	for board: SignBoard in boards:
		assert_bool(board.glow().lit()).override_failure_message(board.text).is_false()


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


## Moves the pointer to a place on the canvas.
func _move(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = get_viewport().get_canvas_transform() * at
	motion.global_position = motion.position
	TestInput.push(self, motion)
	await await_idle_frame()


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
## focus is on it, its point lifted and the board lighter, and hangs level again when both
## have gone. Held down it is pushed back level and stays lit.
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
	assert_float(boards[1].self_modulate.r).is_greater(1.0)
	await _mouse(boards[1].get_global_rect().get_center(), true)
	assert_bool(boards[1].is_pressed()).is_true()
	assert_float(boards[1].rotation).is_equal(0.0)
	assert_bool(boards[1].glow().lit()).is_true()
	assert_bool(boards[1].self_modulate == Color.WHITE).is_true()
	# Let go off the board, so nothing is chosen.
	await _move(Vector2(8.0, 8.0))
	await _mouse(Vector2(8.0, 8.0), false)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	await TestInput.point_at(self, title.cloth())
	assert_float(boards[1].rotation).is_equal(0.0)
	boards[2].grab_focus()
	assert_float(boards[2].rotation).is_equal_approx(turned, 0.0001)
	title.cloth().grab_focus()
	assert_float(boards[2].rotation).is_equal(0.0)
	assert_int(boards[2].z_index).is_equal(boards[0].z_index)


## A lit board has a glow behind it in the plank's own shape, and no line or box is drawn
## round it: lit by the focus as by the pointer, and by nothing else.
func test_a_lit_board_glows_in_its_own_shape() -> void:
	var title: TitleScreen = await _show()
	var board: SignBoard = title.boards()[0]
	var glow: RoomGlow = board.glow()
	assert_bool(glow.lit()).is_false()
	assert_object(board.get_theme_stylebox("focus")).is_instanceof(StyleBoxEmpty)
	assert_bool(glow.show_behind_parent).is_true()
	assert_int(glow.get_index()).is_equal(0)
	assert_bool(glow.shape.is_valid()).is_true()
	board.grab_focus()
	assert_bool(glow.lit()).is_true()
	assert_bool(board.shows_turned()).is_true()
	title.cloth().grab_focus()
	assert_bool(glow.lit()).is_false()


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
	# Nothing is lit on the page while it is left, though the focus is where it was.
	assert_bool(title.cloth().glow().lit()).is_false()
	assert_bool(title.cloth().shows_swollen()).is_false()
	for board: SignBoard in title.boards():
		assert_bool(board.glow().lit()).override_failure_message(board.text).is_false()
		assert_bool(board.shows_turned()).override_failure_message(board.text).is_false()
	await _served(ScreenId.COLLECTION)
