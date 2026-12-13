extends GdUnitTestSuite
## Title boards' words are centred on the board's clear wood, which is measured from the
## board's painting at the current stage (across from the nails to the point, down over its
## filled rows). The centre of the words' ink is within 2 px across and 1 px down, at rest,
## lit and held, at every text size, window size and stage. The words turn with the board.

const SEED: int = 5311
const PAGE: TitlePage = TitlePoster.PAGE
## Largest allowed offset, in pixels, between the centres of a word's ink and the clear wood
## (horizontal, vertical).
const TRUE: Vector2 = Vector2(2.0, 1.0)
## Largest allowed difference, in painting pixels, between the page's clear-wood rectangle and
## the painting's: at the nails (x), at the point (y) and at the rows (z).
const STATED: Vector3 = Vector3(3.0, 2.0, 1.0)
## A position away from every control, where a press is released.
const AWAY: Vector2 = Vector2(4.0, 4.0)

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	get_tree().root.size = ClipCheck.SIZES[0]
	Settings.set_value("reduced_motion", true)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	# A saved run with the tutorial done, so the title shows every board.
	_app.new_run(SEED)
	ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)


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


## The page's clear-wood rectangle for each plank matches its painting at every stage:
## the nails' right edge, where the point begins and the rows the wood fills.
func test_the_page_has_each_planks_clear_wood_as_it_is_painted() -> void:
	assert_int(PAGE.plank_wood.size()).is_equal(RoomParts.PLANKS.size())
	for stage: int in [0, 4, 9]:
		ArtStages.stage_override = stage
		for index: int in RoomParts.PLANKS.size():
			var painted: Rect2 = PlankWood.clear(RoomKit.art(RoomParts.PLANKS[index]).get_image())
			var stated: Rect2 = PAGE.plank_wood[index]
			var message: String = (
				"stage %d %s: painted %s, stated %s"
				% [stage, RoomParts.PLANKS[index], painted, stated]
			)
			(
				assert_float(absf(stated.position.x - painted.position.x))
				. override_failure_message(message)
				. is_less_equal(STATED.x)
			)
			(
				assert_float(absf(stated.end.x - painted.end.x))
				. override_failure_message(message)
				. is_less_equal(STATED.y)
			)
			(
				assert_float(absf(stated.position.y - painted.position.y))
				. override_failure_message(message)
				. is_less_equal(STATED.z)
			)
			(
				assert_float(absf(stated.end.y - painted.end.y))
				. override_failure_message(message)
				. is_less_equal(STATED.z)
			)


## Every board's words, at rest, lit and held, at every text size, window size and stage:
## the centre of their ink is the centre of the painted clear wood and all ink lies on it.
func test_every_boards_words_sit_on_the_middle_of_its_clear_wood() -> void:
	for stage: int in [0, 4, 9]:
		ArtStages.stage_override = stage
		var painted: Array[Rect2] = []
		for plank: String in RoomParts.PLANKS:
			painted.append(PlankWood.clear(RoomKit.art(plank).get_image()))
		for level: int in TextSize.count():
			Settings.set_value(TextSize.SETTING, level)
			for screen_size: Vector2i in ClipCheck.SIZES:
				get_tree().root.size = screen_size
				var title: TitleScreen = await _show()
				var boards: Array[SignBoard] = title.boards()
				assert_int(boards.size()).is_equal(7)
				for index: int in boards.size():
					var board: SignBoard = boards[index]
					var plank_index: int = index % RoomParts.PLANKS.size()
					var plank: String = RoomParts.PLANKS[plank_index]
					(
						assert_bool((board.get_theme_stylebox("normal") as RoomBox).shows(plank))
						. is_true()
					)
					var wood: Rect2 = PlankWood.on_board(
						painted[plank_index],
						RoomKit.art(plank).get_size(),
						RoomKit.part(plank).bleed,
						board.size
					)
					var context: String = (
						"stage %d, text size %d at %s, %s" % [stage, level, screen_size, board.text]
					)
					title.cloth().grab_focus()
					_sits_true(board, wood, context + ", at rest")
					assert_float(board.rotation).is_equal(0.0)
					board.grab_focus()
					_sits_true(board, wood, context + ", lit")
					assert_float(absf(board.rotation)).override_failure_message(context).is_greater(
						0.0
					)
					_press(board, true)
					assert_bool(board.is_pressed()).override_failure_message(context).is_true()
					_sits_true(board, wood, context + ", held down")
					_press(board, false)
				# No press chose anything, so the title is still showing.
				assert_bool(title.is_inside_tree()).is_true()


## The words are drawn by the board itself, so when a lit board turns they turn with it:
## on screen the ink moves to where the rotation about the nails carries it.
func test_the_words_turn_with_their_board_when_it_is_lit() -> void:
	var title: TitleScreen = await _show()
	for board: SignBoard in title.boards():
		assert_array(board.get_children().filter(_says_words)).is_empty()
		title.cloth().grab_focus()
		var ink: Vector2 = board.words_ink().get_center()
		var nails: Vector2 = board.pivot_offset_ratio * board.size
		var level: Vector2 = board.get_global_transform() * ink
		var hung: Vector2 = board.get_global_transform() * nails
		board.grab_focus()
		assert_bool(board.shows_turned()).is_true()
		var turned: Vector2 = board.get_global_transform() * board.words_ink().get_center()
		var carried: Vector2 = hung + (level - hung).rotated(-deg_to_rad(PAGE.plank_swing))
		var message: String = (
			"%s: its ink at %s, its turn carries it to %s" % [board.text, turned, carried]
		)
		assert_float(turned.distance_to(carried)).override_failure_message(message).is_less(0.01)
		assert_float(turned.distance_to(level)).override_failure_message(message).is_greater(0.5)


## Asserts a board's ink is centred on its clear wood and lies within it.
func _sits_true(board: SignBoard, wood: Rect2, context: String) -> void:
	var ink: Rect2 = board.words_ink()
	var off: Vector2 = ink.get_center() - wood.get_center()
	var message: String = (
		"%s: its ink %s is %.2f px across and %.2f px down off the middle of its wood %s"
		% [context, ink, off.x, off.y, wood]
	)
	assert_float(absf(off.x)).override_failure_message(message).is_less_equal(TRUE.x)
	assert_float(absf(off.y)).override_failure_message(message).is_less_equal(TRUE.y)
	assert_bool(wood.encloses(ink)).override_failure_message(message).is_true()


## Presses the mouse on a board's centre, or moves away from every control and releases
## there, so the press selects nothing.
func _press(board: SignBoard, down: bool) -> void:
	var point: Vector2 = board.get_global_transform() * (board.size / 2.0) if down else AWAY
	point = board.get_viewport().get_canvas_transform() * point
	var drag: InputEventMouseMotion = InputEventMouseMotion.new()
	drag.position = point
	drag.global_position = point
	if not down:
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	TestInput.push(self, drag)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.position = point
	click.global_position = point
	TestInput.push(self, click)


func _says_words(child: Node) -> bool:
	return child is Label or child is RichTextLabel
