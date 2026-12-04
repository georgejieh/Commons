extends WalkBase
## The playtest's frames of the title as its poster (ADR 0044), taken once a run from the
## title a saved run is continued from, so its post holds every board: as it opens, with
## the cloth lit, the focus on each board, the pointer over the cloth and a board, each held down,
## the page being left down the road with its clock held at three points, the name being
## pressed at three points, the cloth held down at the first and last stage, the title again
## at each window, text size and corruption stage, the cloth at rest, lit and held down,
## the boards' words on their wood, the demo's sticker over the sun at every stage its
## sheet is painted for, and last the title as the full game shows it, without the
## sticker. The walk's text size, window and stage are put back after. Development only;
## tools/ never ships.

## The corruption stages the title is photographed at: each of its three paintings.
const STAGES: Array[int] = [0, 4, 9]
## The windows it is photographed at: the 16:9 screen and the Steam Deck's 16:10.
const WINDOWS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 800)]
## Where the leaving's clock is held for its frames: near its start, part way and nearly over.
const HELD: Array[float] = [0.35, 0.7, 0.95]
## Away from every control, where the pointer rests between frames.
const AWAY: Vector2 = Vector2(4.0, 4.0)
## How far a board's words may be seen off the middle of its clear wood in a frame, across
## and up and down, in pixels: the page's own limit and a pixel's edge.
const TRUE: Vector2 = Vector2(2.5, 1.5)
## Darker than this, as luminance, a pixel of a board's clear wood is its words' ink.
const INK: float = 0.2
## How far round where a board says its words are a frame is searched for their ink.
const SEARCH: float = 6.0
## The stages the demo's sticker is photographed at: each of its three sheets, and the last.
const STUCK: Array[int] = [0, 4, 7, 9]
## Lighter than this, as luminance, a pixel of the sticker's field is its words' ink.
const PALE: float = 0.4
## How far round where the sticker says a row is a frame is searched for its ink: less
## than the field between two rows.
const ROUND: float = 2.0
## Where the pressing of the name is held for its frames, as shares of its time: its first
## letters coming down, half the word, and the last letters landing.
const PRESSED: Array[float] = [0.15, 0.4, 0.65]

var _shown: bool = false


## Every frame of the title, from the title, which is left showing as the walk had it.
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


## The page as it opens, the cloth lit, then each board with the focus, and the cloth and
## a board under the pointer and held down. One thing is lit in every frame, as in play.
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
		var at: Vector2 = control.get_global_transform_with_canvas() * (control.size / 2.0)
		await _mouse_move(at, 0)
		await _snap("title_hover_%s" % pair[0])
		await _mouse_button(at, true)
		await _snap("title_pressed_%s" % pair[0])
		# Let go away from it, so the press is shown and nothing is chosen.
		await _mouse_move(AWAY, MOUSE_BUTTON_MASK_LEFT)
		await _mouse_button(AWAY, false)
	_expect(_screen_id() == ScreenId.TITLE, "A HELD PRESS LEFT THE TITLE")


## The page left for the collection, its clock held, and the way back to the title. Under
## reduced motion nothing plays, and the collection is simply served.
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


## The title at each window, text size and stage, then all three as the walk had them.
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
				var named: Array = [window.x, window.y, level, stage]
				await _shot("title_%dx%d_size_%d_stage_%d" % named)
	tree.root.size = was_window
	settings.set_value(DisplayFlags.TEXT_SIZE_KEY, was_size)
	ArtStages.stage_override = was_stage
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(30)


## The cloth at rest at every stage, lit and held down at the first and the last, and at
## rest and lit in the smaller window. Then the page as the walk had it.
func _cloth_pairs() -> void:
	var was_window: Vector2i = tree.root.size
	var was_stage: int = ArtStages.stage_override
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		await _cloth_frame(false, "title_cloth_rest_stage_%d" % stage)
		if stage != STAGES[0] and stage != STAGES[-1]:
			continue
		await _cloth_frame(true, "title_cloth_lit_stage_%d" % stage)
		# Held down, from the lit frame.
		var cloth: Control = invoke(_current(), "cloth")
		var at: Vector2 = cloth.get_global_transform_with_canvas() * (cloth.size / 2.0)
		await _mouse_move(at, 0)
		await _mouse_button(at, true)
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


## The demo says it is the demo on a sticker stuck over the poster's sun, and the full
## game has none: the walk fails where the demo's title has no sticker, frames the
## sticker at every stage its sheet is painted for, there and at the largest text in the
## smaller window, and frames the title as the full game shows it, where it fails if the
## sticker is there. Then the page as the walk had it.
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


## Measures in the frame itself, at the first stage, whose sheet is clean, every row of
## the sticker's words: the middle of its ink as it is seen against where the sticker
## sets it, and the middle of all of it against the sticker's middle.
func _sticker_true(stage: int) -> void:
	if headless or stage != STUCK[0]:
		return
	var frame: Image = tree.root.get_texture().get_image()
	var sticker: Control = invoke(_current(), "sticker")
	var rows: Array = invoke(sticker, "row_inks")
	var words: PackedStringArray = invoke(sticker, "rows")
	var whole: Rect2 = Rect2()
	for index: int in rows.size():
		var said: Rect2 = rows[index]
		var seen: Rect2 = _pale_in(frame, sticker, said.grow(ROUND))
		whole = seen if index == 0 else whole.merge(seen)
		var off: Vector2 = seen.get_center() - said.get_center()
		print(
			(
				"TITLE STICKER %s: ink %.1f across, %.1f down off its place"
				% [words[index], off.x, off.y]
			)
		)
		var sits: bool = absf(off.x) <= TRUE.x and absf(off.y) <= TRUE.y
		_expect(sits, "THE STICKER'S WORDS ARE OFF THEIR PLACE: %s" % words[index])
	var from: Vector2 = whole.get_center()
	print(
		"TITLE STICKER all its words: ink %.1f across, %.1f down off its middle" % [from.x, from.y]
	)
	_expect(
		absf(from.x) <= TRUE.x and absf(from.y) <= TRUE.y, "THE STICKER'S WORDS ARE OFF ITS MIDDLE"
	)


## The box of the pale ink seen in a frame within a box of the sticker, both given as
## the sticker gives its rows: from its middle, before its lean.
func _pale_in(frame: Image, sticker: Control, box: Rect2) -> Rect2:
	var lean: float = deg_to_rad(TitlePoster.PAGE.sticker_lean)
	var to_frame: Transform2D = sticker.get_global_transform_with_canvas()
	var back: Transform2D = to_frame.affine_inverse()
	var middle: Vector2 = sticker.size / 2.0
	# The box leans in the frame, so every pixel of the square about it is asked.
	var reach: float = box.position.length() + box.size.length()
	var square: Rect2i = Rect2i(
		Rect2(to_frame * middle, Vector2.ZERO).grow(reach * to_frame.get_scale().x)
	)
	var ink: Rect2 = Rect2()
	var found: bool = false
	for y: int in range(square.position.y, square.end.y):
		for x: int in range(square.position.x, square.end.x):
			var at: Vector2 = (back * Vector2(x + 0.5, y + 0.5) - middle).rotated(-lean)
			if box.has_point(at) and frame.get_pixel(x, y).get_luminance() > PALE:
				ink = ink.expand(at) if found else Rect2(at, Vector2.ZERO)
				found = true
	return ink


## The boards' words on their wood: at every stage with the first board lit, at the
## smallest and the largest text, with a board held down, and in the smaller window.
## Then the page as the walk had it.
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
		# A board held down, from that frame: the one in the middle of the post.
		var boards: Array = invoke(_current(), "boards")
		var held: Control = boards[int(boards.size() * 0.5)]
		var at: Vector2 = held.get_global_transform_with_canvas() * (held.size / 2.0)
		await _mouse_move(at, 0)
		await _mouse_button(at, true)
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


## Measures in the frame itself, at the first stage, whose wood is clean, every board
## that hangs level: the middle of its words' ink as it is seen against the middle of its
## clear wood. The suite holds where a board says its words are; this holds what is drawn.
## It prints where every board's clear wood lies in the frame, hung level, and the nails
## it turns on, for rules to be drawn through it.
func _boards_true(named: String, stage: int) -> void:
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
			"TITLE BOARD WOOD %s, %s: %s nails %s turned %.2f" % [named, words, wood, nails, turned]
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
				% [named, words, off.x, off.y]
			)
		)
		var sits: bool = absf(off.x) <= TRUE.x and absf(off.y) <= TRUE.y
		_expect(sits, "A BOARD'S WORDS ARE OFF ITS WOOD: %s" % words)


## The box of the ink in a box of a frame: every pixel dark enough to be a board's words.
func _ink_in(frame: Image, box: Rect2i) -> Rect2:
	var ink: Rect2i = Rect2i()
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			if frame.get_pixel(x, y).get_luminance() < INK:
				var pixel: Rect2i = Rect2i(x, y, 1, 1)
				ink = pixel if ink.size == Vector2i.ZERO else ink.merge(pixel)
	return Rect2(ink)


## The name being pressed, held at three points of its time, then whole again. The page
## has just been come back to and presses its name itself, which would move the clock
## under a held frame, so the walk waits for that to end first.
func _name_frames() -> void:
	var word: Control = invoke(_current(), "word")
	await _frames(2)
	if not await _until(func() -> bool: return bool(invoke(word, "is_printed"))):
		_fail("THE TITLE'S NAME WAS NEVER PRESSED WHOLE")
	var whole: float = invoke(word, "seconds")
	for index: int in PRESSED.size():
		word.set("clock", whole * PRESSED[index])
		await _snap("title_name_pressing_%d" % index)
	word.set("clock", whole)
	await _frames(2)


## One frame of the title shown afresh, the cloth lit or the focus on the first board.
func _cloth_frame(lit: bool, named: String) -> void:
	app.call("show_screen", ScreenId.TITLE, true)
	await _frames(20)
	var title: Node = _current()
	var boards: Array = invoke(title, "boards")
	var held: Control = invoke(title, "cloth") if lit else boards[0]
	held.grab_focus()
	await _frames(20)
	await _shot(named)
