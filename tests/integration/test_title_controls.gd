extends GdUnitTestSuite
## The title's controls as things in its poster (ADR 0044): every control the title had is
## there and leads where it says; the cloth shows its own lit picture under the hand and
## takes a press only on itself; one thing is lit at a time, a board by a glow in its own
## shape; the keys and the pad reach everything; and the page is left down the road, once,
## with nothing lit.

const SEED: int = 5311
const PAGE: TitlePage = TitlePoster.PAGE
## How far the lit cloth's lightness stands from the cloth's at rest, on the average, and
## how far its lighter rays stand from its darker, each as a share of white: enough to
## find it in a copy with no colour.
const TOLD: float = 0.06
const RAYS: float = 0.15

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


## While the pointer or the focus is on it the cloth shows its lit picture, laid exactly
## over the cloth in the painting, and none of it when both have gone. Held down it keeps
## the picture, darkened as a pressed board is. Nothing of the cloth is moved, stretched
## or glowed over.
func test_the_cloth_shows_its_lit_picture_under_the_hand() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	var poster: TitlePoster = title.poster()
	assert_bool(cloth.has_focus()).is_true()
	assert_bool(cloth.lit()).is_true()
	assert_float(cloth.lit_share()).is_equal(1.0)
	assert_bool(cloth.picture_ink() == Color.WHITE).is_true()
	var box: Rect2 = Rect2(PAGE.cloth[0], Vector2.ZERO)
	for point: Vector2 in PAGE.cloth:
		box = box.expand(point)
	# The picture is cut to the box that holds the cloth's outline, and lies there.
	assert_vector(cloth.lit_picture().get_size()).is_equal(box.size)
	var lies: Rect2 = cloth.picture_on_screen()
	var wanted: Rect2 = poster.box_on_screen(box)
	assert_float(lies.position.distance_to(wanted.position)).is_less(0.05)
	assert_float(lies.end.distance_to(wanted.end)).is_less(0.05)
	assert_array(cloth.find_children("*", "RoomGlow", true, false)).is_empty()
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
	assert_float(cloth.picture_ink().get_luminance()).is_less(Color.WHITE.get_luminance())


## The lit cloth is a picture painted for it at every stage the painting has, and it is
## told from the cloth at rest by lightness and pattern, never by colour alone: over the
## cloth its lightness moves by a good part of the scale, in broad rays lighter and darker
## than one another. The tool that cuts it and the page agree on the cloth's outline.
func test_the_lit_cloth_is_painted_for_every_stage_and_told_by_lightness() -> void:
	var box: Rect2 = Rect2(PAGE.cloth[0], Vector2.ZERO)
	for point: Vector2 in PAGE.cloth:
		box = box.expand(point)
	var files: Dictionary[int, String] = {}
	for stage: int in [0, 3, 4, 6, 7, 9]:
		ArtStages.stage_override = stage
		var lit: Texture2D = RoomKit.art(RoomParts.CLOTH_LIT)
		files[stage] = lit.resource_path
		var painted: Image = lit.get_image()
		var rest: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
		var moved: float = 0.0
		var lights: Array[float] = []
		for x: int in range(0, painted.get_width(), 3):
			for y: int in range(0, painted.get_height(), 3):
				var shown: Color = painted.get_pixel(x, y)
				if shown.a < 0.99:
					continue
				var was: Color = rest.get_pixelv(Vector2i(box.position) + Vector2i(x, y))
				moved += absf(shown.get_luminance() - was.get_luminance())
				lights.append(shown.get_luminance())
		lights.sort()
		var said: String = "stage %d" % stage
		assert_int(lights.size()).override_failure_message(said).is_greater(5000)
		assert_float(moved / lights.size()).override_failure_message(said).is_greater(TOLD)
		var rays: float = lights[int(lights.size() * 0.9)] - lights[int(lights.size() * 0.1)]
		assert_float(rays).override_failure_message(said).is_greater(RAYS)
	assert_str(files[0]).is_equal("res://data/ui/atlas/title/ui_title_cloth_lit_s0.tres")
	assert_str(files[3]).is_equal(files[0])
	assert_str(files[4]).is_equal("res://data/ui/atlas/title/ui_title_cloth_lit_s4.tres")
	assert_str(files[6]).is_equal(files[4])
	assert_str(files[7]).is_equal("res://data/ui/atlas/title/ui_title_cloth_lit.tres")
	assert_str(files[9]).is_equal(files[7])
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tools/title_parts.json")
	)
	var cut: Array = data["paintings"]["cloth_lit"]["outline"]
	assert_int(cut.size()).is_equal(PAGE.cloth.size())
	for index: int in cut.size():
		assert_vector(Vector2(cut[index][0], cut[index][1])).is_equal(PAGE.cloth[index])


## One thing is lit at a time: the pointer takes the focus with it, so the cloth is
## unlit while the hand is on a board, what is lit is what a key would press, and every
## board's glow is in the page's own light.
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
	# The pointer gone to bare sky, the last thing it was on stays lit, and only that.
	await _move(Vector2(8.0, 8.0))
	assert_bool(cloth.lit()).is_true()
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
	assert_bool(title.cloth().lit()).is_false()
	for board: SignBoard in title.boards():
		assert_bool(board.glow().lit()).override_failure_message(board.text).is_false()
		assert_bool(board.shows_turned()).override_failure_message(board.text).is_false()
	await _served(ScreenId.COLLECTION)
