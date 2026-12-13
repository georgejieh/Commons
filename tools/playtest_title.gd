extends WalkBase
## Playtest frames of the title poster, taken once per run from a title a saved run continues
## from: focus and pointer states, page leaving, each window, text size and corruption stage,
## and the demo sticker. The walk's text size, window and stage are restored afterwards.

## Corruption stages at which the title is photographed, one per painting.
const STAGES: Array[int] = [0, 4, 9]
## Window sizes at which the title is photographed: 16:9 and the Steam Deck's 16:10.
const WINDOWS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 800)]
## Points of the leaving animation's clock (0 to 1) that are photographed.
const HELD: Array[float] = [0.35, 0.7, 0.95]
## Pointer position between frames, away from every control.
const AWAY: Vector2 = Vector2(4.0, 4.0)
## Largest horizontal and vertical offset in pixels allowed between the centre of a board's words
## and the centre of its clear wood in a frame.
const TRUE: Vector2 = Vector2(2.5, 1.5)
## Luminance below which a pixel of a board's clear wood counts as the words' ink.
const INK: float = 0.2
## Margin in pixels around a board's expected word area that is searched for ink.
const SEARCH: float = 6.0
## Corruption stages at which the demo's sticker is photographed: each of its three sheets and
## the last.
const STUCK: Array[int] = [0, 4, 7, 9]
## Luminance above which a pixel of the sticker counts as its words' ink.
const PALE: float = 0.4
## Margin in pixels around a sticker row's expected area that is searched for ink; smaller than
## the gap between two rows.
const ROUND: float = 2.0
## Points of the name-press clock (0 to 1) that are photographed: first letters coming down,
## half the word, and the last letters landing.
const PRESSED: Array[float] = [0.15, 0.4, 0.65]

var _shown: bool = false


## Takes every title frame, starting from the title, and leaves it as the walk had it.
func states() -> void:
	if _shown or not _current().has_method("boards"):
		return
	_shown = true
	await _answers()
	await _leaving_frames()
	await _name_frames()
	await _sized()
	await _cloth_pairs()
	await _board_frames()
	await _demo_sticker()


## Takes frames of the page as it opens with the cloth lit, each board focused, and the cloth and
## a board under the pointer and held down. Exactly one control is lit in each frame, as in play.
func _answers() -> void:
	var title: Node = _current()
	var cloth: Control = invoke(title, "cloth")
	var boards: Array = invoke(title, "boards")
	await _mouse_move(AWAY, 0)
	cloth.grab_focus()
	await _shot("title_rest")
	for index: int in boards.size():
		var board: Control = boards[index]
		board.grab_focus()
		await _snap("title_focus_board_%d" % index)
	for pair: Array in [["cloth", cloth], ["board", boards[1]]]:
		var control: Control = pair[1]
		var center: Vector2 = control.get_global_transform_with_canvas() * (control.size / 2.0)
		await _mouse_move(center, 0)
		await _snap("title_hover_%s" % pair[0])
		await _mouse_button(center, true)
		await _snap("title_pressed_%s" % pair[0])
		# Release away from the control, so the press is shown without choosing anything.
		await _mouse_move(AWAY, MOUSE_BUTTON_MASK_LEFT)
		await _mouse_button(AWAY, false)
	_expect(_screen_id() == ScreenId.TITLE, "A HELD PRESS LEFT THE TITLE")


## Takes frames of the page being left for the collection, with its clock held, then returns to
## the title. With reduced motion nothing plays and the collection shows immediately.
func _leaving_frames() -> void:
	var button: Button = _button_in(_current(), tr("title.collection"))
	await _press(button)
	var leaving: Object = null
	for child: Node in _current().get_children():
		if child.has_method("hold"):
			leaving = child
	if leaving != null:
		for index: int in HELD.size():
			leaving.call("hold", HELD[index])
			await _snap("title_leaving_%d" % index)
		leaving.call("finish")
	if not await _until(func() -> bool: return _screen_id() == ScreenId.COLLECTION):
		_fail("THE TITLE'S BOARD DID NOT LEAD TO THE COLLECTION")
	await _click_button_with_text(tr("coll.back"))
	if not await _until(func() -> bool: return _screen_id() == ScreenId.TITLE):
		_fail("THE COLLECTION DID NOT LEAD BACK TO THE TITLE")


## Takes the title at each window, text size and stage, then restores all three.
func _sized() -> void:
	var settings: SettingsStore = DisplayFlags.settings(tree.root)
	var was_size: int = int(settings.value(DisplayFlags.TEXT_SIZE_KEY))
	var was_window: Vector2i = tree.root.size
	var was_stage: int = ArtStages.stage_override
	for window: Vector2i in WINDOWS:
		tree.root.size = window
		for level: int in TextSize.count():
			settings.set_value(DisplayFlags.TEXT_SIZE_KEY, level)
			for stage: int in STAGES:
				ArtStages.stage_override = stage
				app.call("show_screen", ScreenId.TITLE, true)
				await _frames(20)
				var frame_args: Array = [window.x, window.y, level, stage]
				await _shot("title_%dx%d_size_%d_stage_%d" % frame_args)
	tree.root.size = was_window
	settings.set_value(DisplayFlags.TEXT_SIZE_KEY, was_size)
	ArtStages.stage_override = was_stage
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(30)


## Takes the cloth at rest at every stage, lit and held down at the first and last, and at rest
## and lit in the smaller window. Then restores the page.
func _cloth_pairs() -> void:
	var was_window: Vector2i = tree.root.size
	var was_stage: int = ArtStages.stage_override
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		await _cloth_frame(false, "title_cloth_rest_stage_%d" % stage)
		if stage != STAGES[0] and stage != STAGES[-1]:
			continue
		await _cloth_frame(true, "title_cloth_lit_stage_%d" % stage)
		# Hold it down, starting from the lit frame.
		var cloth: Control = invoke(_current(), "cloth")
		var center: Vector2 = cloth.get_global_transform_with_canvas() * (cloth.size / 2.0)
		await _mouse_move(center, 0)
		await _mouse_button(center, true)
		await _snap("title_cloth_held_stage_%d" % stage)
		await _mouse_move(AWAY, MOUSE_BUTTON_MASK_LEFT)
		await _mouse_button(AWAY, false)
	ArtStages.stage_override = STAGES[0]
	tree.root.size = WINDOWS[-1]
	await _cloth_frame(false, "title_cloth_rest_1280x800")
	await _cloth_frame(true, "title_cloth_lit_1280x800")
	tree.root.size = was_window
	ArtStages.stage_override = was_stage
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(30)


## The demo's title has a sticker over the poster's sun and the full game's has none. Fails if
## the demo's title has no sticker, photographs it at every stage its sheet is painted for (also
## at the largest text in the smaller window), then photographs the full game's title, failing if
## the sticker is there. Then restores the page.
func _demo_sticker() -> void:
	if not bool(app.get("demo")):
		return
	if invoke(_current(), "sticker") == null:
		_fail("THE DEMO'S TITLE HAS NO STICKER")
	var settings: SettingsStore = DisplayFlags.settings(tree.root)
	var was_size: int = int(settings.value(DisplayFlags.TEXT_SIZE_KEY))
	var was_window: Vector2i = tree.root.size
	var was_stage: int = ArtStages.stage_override
	for stage: int in STUCK:
		ArtStages.stage_override = stage
		settings.set_value(DisplayFlags.TEXT_SIZE_KEY, 0)
		await _cloth_frame(true, "title_sticker_stage_%d" % stage)
		_sticker_true(stage)
		tree.root.size = WINDOWS[-1]
		settings.set_value(DisplayFlags.TEXT_SIZE_KEY, TextSize.count() - 1)
		await _cloth_frame(true, "title_sticker_1280x800_largest_stage_%d" % stage)
		tree.root.size = was_window
	settings.set_value(DisplayFlags.TEXT_SIZE_KEY, was_size)
	ArtStages.stage_override = was_stage
	app.set("demo", false)
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(30)
	if invoke(_current(), "sticker") != null:
		_fail("THE FULL GAME'S TITLE HAS THE DEMO'S STICKER")
	await _shot("title_full_game")
	app.set("demo", true)
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(30)


## Measures the rendered frame at the first stage, whose sheet is clean: for every row of the
## sticker's words, the centre of its ink against its expected position, and the centre of all
## the ink against the sticker's centre.
func _sticker_true(stage: int) -> void:
	if headless or stage != STUCK[0]:
		return
	var frame: Image = tree.root.get_texture().get_image()
	var sticker: Control = invoke(_current(), "sticker")
	var rows: Array = invoke(sticker, "row_inks")
	var words: PackedStringArray = invoke(sticker, "rows")
	var all_ink: Rect2 = Rect2()
	for index: int in rows.size():
		var said: Rect2 = rows[index]
		var seen: Rect2 = _pale_in(frame, sticker, said.grow(ROUND))
		all_ink = seen if index == 0 else all_ink.merge(seen)
		var off: Vector2 = seen.get_center() - said.get_center()
		print(
			(
				"TITLE STICKER %s: ink %.1f across, %.1f down off its place"
				% [words[index], off.x, off.y]
			)
		)
		var sits: bool = absf(off.x) <= TRUE.x and absf(off.y) <= TRUE.y
		_expect(sits, "THE STICKER'S WORDS ARE OFF THEIR PLACE: %s" % words[index])
	var all_offset: Vector2 = all_ink.get_center()
	print(
		(
			"TITLE STICKER all its words: ink %.1f across, %.1f down off its middle"
			% [all_offset.x, all_offset.y]
		)
	)
	_expect(
		absf(all_offset.x) <= TRUE.x and absf(all_offset.y) <= TRUE.y,
		"THE STICKER'S WORDS ARE OFF ITS MIDDLE"
	)


## Returns the bounding box of the pale ink in `frame` inside `box` of the sticker. `box` and
## the result are in the sticker's own coordinates, from its middle, before its lean.
func _pale_in(frame: Image, sticker: Control, box: Rect2) -> Rect2:
	var lean: float = deg_to_rad(TitlePoster.PAGE.sticker_lean)
	var to_frame: Transform2D = sticker.get_global_transform_with_canvas()
	var back: Transform2D = to_frame.affine_inverse()
	var middle: Vector2 = sticker.size / 2.0
	# The box is tilted in the frame, so check every pixel of the square around it.
	var reach: float = box.position.length() + box.size.length()
	var square: Rect2i = Rect2i(
		Rect2(to_frame * middle, Vector2.ZERO).grow(reach * to_frame.get_scale().x)
	)
	var ink: Rect2 = Rect2()
	var found: bool = false
	for y: int in range(square.position.y, square.end.y):
		for x: int in range(square.position.x, square.end.x):
			var local: Vector2 = (back * Vector2(x + 0.5, y + 0.5) - middle).rotated(-lean)
			if box.has_point(local) and frame.get_pixel(x, y).get_luminance() > PALE:
				ink = ink.expand(local) if found else Rect2(local, Vector2.ZERO)
				found = true
	return ink


## Takes frames of the boards' words on their wood at every stage with the first board lit, at
## the smallest and largest text, with a board held down, and in the smaller window. Then
## restores the page.
func _board_frames() -> void:
	var settings: SettingsStore = DisplayFlags.settings(tree.root)
	var was_size: int = int(settings.value(DisplayFlags.TEXT_SIZE_KEY))
	var was_window: Vector2i = tree.root.size
	var was_stage: int = ArtStages.stage_override
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		settings.set_value(DisplayFlags.TEXT_SIZE_KEY, TextSize.count() - 1)
		await _cloth_frame(false, "title_boards_largest_stage_%d" % stage)
		_boards_true("largest", stage)
		settings.set_value(DisplayFlags.TEXT_SIZE_KEY, 0)
		await _cloth_frame(false, "title_boards_smallest_stage_%d" % stage)
		_boards_true("smallest", stage)
		# Hold down the board in the middle of the post, starting from that frame.
		var boards: Array = invoke(_current(), "boards")
		var held: Control = boards[int(boards.size() * 0.5)]
		var center: Vector2 = held.get_global_transform_with_canvas() * (held.size / 2.0)
		await _mouse_move(center, 0)
		await _mouse_button(center, true)
		await _snap("title_boards_held_stage_%d" % stage)
		await _mouse_move(AWAY, MOUSE_BUTTON_MASK_LEFT)
		await _mouse_button(AWAY, false)
		tree.root.size = WINDOWS[-1]
		await _cloth_frame(false, "title_boards_1280x800_stage_%d" % stage)
		tree.root.size = was_window
	settings.set_value(DisplayFlags.TEXT_SIZE_KEY, was_size)
	ArtStages.stage_override = was_stage
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(30)


## Measures the rendered frame at the first stage, whose wood is clean: for every board that
## hangs level, the centre of its words' ink against the centre of its clear wood. This checks
## what is drawn, while the test suite checks where a board says its words are. Also prints each
## board's clear wood rectangle in the frame, hung level, and the nail position it turns on.
func _boards_true(size_label: String, stage: int) -> void:
	if headless or stage != STAGES[0]:
		return
	var frame: Image = tree.root.get_texture().get_image()
	var boards: Array = invoke(_current(), "boards")
	for board: Control in boards:
		var clear: Rect2 = invoke(board, "clear_wood")
		var words: String = board.get("text")
		var post: CanvasItem = board.get_parent()
		var level: Transform2D = post.get_global_transform_with_canvas()
		level *= Transform2D(0.0, board.position)
		var nails: Vector2 = level * (board.pivot_offset + board.pivot_offset_ratio * board.size)
		var wood: Rect2 = level * clear
		var turned: float = board.rotation_degrees
		print(
			(
				"TITLE BOARD WOOD %s, %s: %s nails %s turned %.2f"
				% [size_label, words, wood, nails, turned]
			)
		)
		if board.rotation != 0.0:
			continue
		var set_at: Rect2 = invoke(board, "words_ink")
		var said: Rect2 = level * set_at
		var seen: Rect2 = _ink_in(frame, Rect2i(said.grow(SEARCH).intersection(wood)))
		var off: Vector2 = seen.get_center() - wood.get_center()
		print(
			(
				"TITLE BOARD %s, %s: ink %.1f across, %.1f down off its wood"
				% [size_label, words, off.x, off.y]
			)
		)
		var sits: bool = absf(off.x) <= TRUE.x and absf(off.y) <= TRUE.y
		_expect(sits, "A BOARD'S WORDS ARE OFF ITS WOOD: %s" % words)


## Returns the bounding box of the dark pixels (a board's words) inside `box` of `frame`.
func _ink_in(frame: Image, box: Rect2i) -> Rect2:
	var ink: Rect2i = Rect2i()
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			if frame.get_pixel(x, y).get_luminance() < INK:
				var pixel: Rect2i = Rect2i(x, y, 1, 1)
				ink = pixel if ink.size == Vector2i.ZERO else ink.merge(pixel)
	return Rect2(ink)


## Takes frames of the name being pressed, held at three points of its clock, then whole again.
## The page presses its own name when it is returned to, which would move the clock under a held
## frame, so the walk waits for that to finish first.
func _name_frames() -> void:
	var word: Control = invoke(_current(), "word")
	await _frames(2)
	if not await _until(func() -> bool: return bool(invoke(word, "is_printed"))):
		_fail("THE TITLE'S NAME WAS NEVER PRESSED WHOLE")
	var full_seconds: float = invoke(word, "seconds")
	for index: int in PRESSED.size():
		word.set("clock", full_seconds * PRESSED[index])
		await _snap("title_name_pressing_%d" % index)
	word.set("clock", full_seconds)
	await _frames(2)


## Takes one frame of the freshly shown title, with the cloth focused if `lit`, else the first
## board.
func _cloth_frame(lit: bool, frame_name: String) -> void:
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(20)
	var title: Node = _current()
	var boards: Array = invoke(title, "boards")
	var focus_target: Control = invoke(title, "cloth") if lit else boards[0]
	focus_target.grab_focus()
	await _frames(20)
	await _shot(frame_name)
