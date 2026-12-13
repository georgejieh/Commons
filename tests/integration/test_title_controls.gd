extends GdUnitTestSuite
## The title's controls in its poster: every control is present and leads where its label
## says, the cloth shows its lit picture and takes presses only on itself, one control is lit
## at a time, keys and pad reach everything, and leaving the page happens once with nothing lit.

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


## Creates a profile with a saved run and the tutorial done, which gives the fullest title.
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
	# The banner shows the name alone: no subtitle line, and no demo or build mark anywhere.
	assert_bool(title.has_method("line")).is_false()
	assert_str(tr("title.subtitle")).is_equal("title.subtitle")
	for shown: Node in title.find_children("*", "Control", true, false):
		var words: String = str(shown.get("text")) if "text" in shown else ""
		assert_bool(words.containsn("demo")).override_failure_message(words).is_false()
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


## While the pointer or focus is on the cloth it shows its lit picture, lightened and laid
## exactly over the cloth, cut to its painted silhouette and with no glow around it; the
## picture disappears when both leave. Held down it keeps the picture, darkened below the
## cloth at rest. The cloth itself is not moved or stretched.
func test_the_cloth_shows_its_lit_picture_under_the_hand() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	var poster: TitlePoster = title.poster()
	assert_bool(cloth.has_focus()).is_true()
	assert_bool(cloth.lit()).is_true()
	assert_float(cloth.lit_share()).is_equal(1.0)
	var lift: float = PAGE.cloth_lift
	assert_bool(cloth.picture_ink() == Color(lift, lift, lift)).is_true()
	assert_float(lift).is_greater(1.0)
	var box: Rect2 = Rect2(PAGE.cloth[0], Vector2.ZERO)
	for point: Vector2 in PAGE.cloth:
		box = box.expand(point)
	# The picture is cut to the box around the cloth's outline and sits there.
	assert_vector(cloth.lit_picture().get_size()).is_equal(box.size)
	var picture_rect: Rect2 = cloth.picture_on_screen()
	var expected_rect: Rect2 = poster.box_on_screen(box)
	assert_float(picture_rect.position.distance_to(expected_rect.position)).is_less(0.05)
	assert_float(picture_rect.end.distance_to(expected_rect.end)).is_less(0.05)
	# The cloth has no glow, and its lit picture is cut to the painted silhouette and sits
	# where the painting's box around the cloth does.
	assert_array(cloth.find_children("*", "RoomGlow", true, false)).is_empty()
	assert_int(cloth.picture_clip().clip_children).is_equal(CanvasItem.CLIP_CHILDREN_ONLY)
	assert_bool(cloth.picture_clip().is_ancestor_of(cloth.picture_layer())).is_true()
	var mask_at: Rect2 = poster.box_on_screen(Rect2(ClothSilhouette.box_of(PAGE.cloth)))
	var silhouette_box: Rect2 = cloth.silhouette_rect()
	assert_float((cloth.position + silhouette_box.position).distance_to(mask_at.position)).is_less(
		0.05
	)
	assert_float(silhouette_box.size.distance_to(mask_at.size)).is_less(0.05)
	var lit_outline: PackedVector2Array = cloth.outline_on_screen()
	title.boards()[0].grab_focus()
	await await_idle_frame()
	assert_bool(cloth.lit()).is_false()
	assert_float(cloth.lit_share()).is_equal(0.0)
	var outline: PackedVector2Array = cloth.outline_on_screen()
	for index: int in outline.size():
		var painted: Vector2 = poster.on_screen(PAGE.cloth[index])
		assert_float(outline[index].distance_to(painted)).is_less(0.01)
		assert_float(outline[index].distance_to(lit_outline[index])).is_less(0.01)
	cloth.grab_focus()
	assert_float(cloth.lit_share()).is_equal(1.0)
	await _mouse(poster.on_screen(PAGE.cloth_middle), true)
	assert_bool(cloth.is_pressed()).is_true()
	assert_bool(cloth.has_focus()).is_true()
	assert_float(cloth.lit_share()).is_equal(1.0)
	assert_bool(cloth.picture_ink() == PAGE.cloth_press).is_true()
	assert_float(PAGE.cloth_press.get_luminance()).is_less(1.0 - CommonsTheme.PRESS_DARKEN)


## Only one control is lit at a time: the pointer moves the focus with it, so the cloth is
## unlit while the pointer is on a board, the lit control is the one a key would press, and
## every board's glow uses the page's light colour.
func test_one_thing_is_lit_at_a_time() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	var boards: Array[SignBoard] = title.boards()
	assert_bool(cloth.lit()).is_true()
	for board: SignBoard in boards:
		assert_bool(board.glow().lit()).override_failure_message(board.text).is_false()
		assert_object(board.glow().material).is_same(boards[0].glow().material)
	var light: ShaderMaterial = boards[0].glow().material as ShaderMaterial
	assert_object(light.shader).is_same(RoomGlow.SHADER)
	assert_bool(light.get_shader_parameter("glow") == PAGE.glow_color).is_true()
	await TestInput.point_at(self, boards[1])
	assert_bool(boards[1].has_focus()).is_true()
	assert_bool(boards[1].glow().lit()).is_true()
	assert_bool(cloth.lit()).is_false()
	assert_float(cloth.lit_share()).is_equal(0.0)
	await TestInput.point_at(self, cloth)
	assert_bool(cloth.has_focus()).is_true()
	assert_bool(cloth.lit()).is_true()
	assert_float(cloth.lit_share()).is_equal(1.0)
	assert_bool(boards[1].glow().lit()).is_false()
	# With the pointer over empty sky, the last control it was on stays lit and nothing else.
	await _move(Vector2(8.0, 8.0))
	assert_bool(cloth.lit()).is_true()
	for board: SignBoard in boards:
		assert_bool(board.glow().lit()).override_failure_message(board.text).is_false()


func test_a_press_counts_on_the_cloth_and_not_in_the_corners_of_its_box() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	# The cloth's box has a free corner where there is only sky.
	var sky: Vector2 = title.poster().on_screen(Vector2(990.0, 660.0))
	assert_bool(cloth.get_global_rect().has_point(sky)).is_true()
	await _click(sky)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	await _click(title.poster().on_screen(PAGE.cloth_middle))
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.RUN_SETUP)


## Clicks the left button at a canvas position.
func _click(canvas_point: Vector2) -> void:
	await _mouse(canvas_point, true)
	await _mouse(canvas_point, false)


## Moves the pointer to a canvas position.
func _move(canvas_point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = get_viewport().get_canvas_transform() * canvas_point
	motion.global_position = motion.position
	TestInput.push(self, motion)
	await await_idle_frame()


## Presses (`down`) or releases the left button at a canvas position.
func _mouse(canvas_point: Vector2, down: bool) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.position = get_viewport().get_canvas_transform() * canvas_point
	click.global_position = click.position
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	TestInput.push(self, click)
	await await_idle_frame()


## A board turns on its nails and stays turned, with its point lifted and lighter, while the
## pointer or focus is on it, and hangs level again when both leave. Held down it is level
## and stays lit.
func test_a_board_stays_turned_while_the_hand_is_on_it() -> void:
	var title: TitleScreen = await _show()
	var boards: Array[SignBoard] = title.boards()
	var turned: float = -deg_to_rad(PAGE.plank_swing)
	assert_float(boards[1].rotation).is_equal(0.0)
	await TestInput.point_at(self, boards[1])
	assert_bool(boards[1].shows_turned()).is_true()
	assert_float(boards[1].rotation).is_equal_approx(turned, 0.0001)
	assert_float(boards[0].rotation).is_equal(0.0)
	# The lifted point is drawn over the neighbouring boards.
	var tip: Vector2 = boards[1].get_global_transform() * Vector2(boards[1].size.x, 0.0)
	assert_float(tip.y).is_less(boards[1].global_position.y - 3.0)
	assert_int(boards[1].z_index).is_greater(boards[0].z_index)
	assert_float(boards[1].self_modulate.r).is_greater(1.0)
	await _mouse(boards[1].get_global_rect().get_center(), true)
	assert_bool(boards[1].is_pressed()).is_true()
	assert_float(boards[1].rotation).is_equal(0.0)
	assert_bool(boards[1].glow().lit()).is_true()
	assert_bool(boards[1].self_modulate == Color.WHITE).is_true()
	# Release off the board so nothing is chosen.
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


## A lit board has a glow behind it in the plank's own shape and no outline or box, lit by
## focus or pointer only.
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


## Keys move focus from the cloth to the boards, down them and back; a pad's D-pad does the same.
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


## With motion on, a press starts leaving the page: the title stays while the light fills it,
## a second press on another control does nothing, and the first press's screen is shown.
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
	# Nothing is lit while the page is being left, though focus stays where it was.
	assert_bool(title.cloth().lit()).is_false()
	for board: SignBoard in title.boards():
		assert_bool(board.glow().lit()).override_failure_message(board.text).is_false()
		assert_bool(board.shows_turned()).override_failure_message(board.text).is_false()
	await _served(ScreenId.COLLECTION)
