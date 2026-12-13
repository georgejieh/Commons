class_name TitleScreen
extends Control
## The title screen, built over a painted poster (TitlePoster): a New Run cloth and a
## signpost of boards for Continue, collection, history, tutorial replay, settings, credits
## and Quit. Leaving by any board but Quit goes through RoomLeaving.

## Positions on the poster and the page's lettering.
const PAGE: TitlePage = TitlePoster.PAGE
## Node name of the tutorial replay board, for tests.
const REPLAY: String = "ReplayArrival"

var _app: App
var _poster: TitlePoster = null
var _stamp: FileStamp = null
var _sticker: DemoSticker = null
var _word: TitleWord = null
var _cloth: ClothButton = null
var _boards: Array[SignBoard] = []
## Material giving every lit piece on the page the room's glow.
var _light: ShaderMaterial = ShaderMaterial.new()
## Seconds from opening until the last piece is in; 0 with reduced motion.
var _arrives_in: float = 0.0
## True once the page is being left (happens once).
var _leaving: bool = false
## Number of notice choices built so far; each choice is a board on its own plank.
var _choices: int = 0


## Builds the title and starts its entrance animation; call once.
func open(app: App) -> void:
	_app = app
	# Read the art's corruption stage afresh, as a run's start does.
	ArtStages.latch(Saves.profile_service())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_poster = TitlePoster.new()
	add_child(_poster)
	_word = TitleWord.new(tr("game.title"), RoomKit.art(RoomParts.NAME), PAGE.name_letters)
	_light.shader = RoomGlow.SHADER
	_light.set_shader_parameter("glow", PAGE.glow_color)
	_cloth = _make_cloth()
	_cloth.pressed.connect(_show.bind(ScreenId.RUN_SETUP))
	_takes_focus(_cloth)
	for piece: Control in [_word, _cloth] as Array[Control]:
		_poster.add_child(piece)
	_nail_boards()
	_file_card()
	if _app.demo:
		# In the demo, a sticker over the poster's sun says so.
		_sticker = DemoSticker.new()
		_poster.add_child(_sticker)
	_poster.resized.connect(_place)
	_place()
	_arrive()
	_cloth.grab_focus()
	_notices()


## The cloth button that starts a run, with its lit picture and its lettering art (plain, and
## with the lit weave through it). The text names the control for focus and screen readers.
func _make_cloth() -> ClothButton:
	var lit: Texture2D = RoomKit.art(RoomParts.CLOTH_GLOW)
	var brushed: Texture2D = RoomKit.art(RoomParts.CLOTH_WORDS)
	var woven: Texture2D = RoomKit.art(RoomParts.CLOTH_WORDS_LIT)
	var ink: Vector2 = PAGE.cloth_lit_ink
	var lit_response: Vector3 = Vector3(ink.x, ink.y, PAGE.cloth_lift)
	return ClothButton.new(tr("title.new_run"), lit, brushed, woven, lit_response, PAGE.cloth_press)


## Adds the boards down the post, in order, and wires keyboard and gamepad focus from the
## cloth down the boards and back.
func _nail_boards() -> void:
	if _app.has_saved_run():
		_board("title.continue", func() -> void: _leave(_app.resume_to_screen))
	_board("title.collection", _show.bind(ScreenId.COLLECTION))
	_board("title.history", _show.bind(ScreenId.VILLAGE_HISTORY))
	if ProfileSeen.has(Saves.profile_service(), ProfileSeen.TUTORIAL):
		# The replayed tutorial is never saved and ends at the title, so a saved run and the
		# profile are unchanged.
		var replay: SignBoard = _board(
			"title.replay_arrival", func() -> void: _leave(_app.arrival.start.bind(true))
		)
		replay.name = REPLAY
	_board("title.settings", _show.bind(ScreenId.SETTINGS))
	_board("title.credits", _show.bind(ScreenId.CREDITS))
	_board("title.quit", func() -> void: get_tree().quit())
	var previous: Control = _cloth
	for board: SignBoard in _boards:
		board.focus_neighbor_left = _cloth.get_path()
		board.focus_neighbor_top = previous.get_path()
		previous.focus_neighbor_bottom = board.get_path()
		previous = board
	_cloth.focus_neighbor_right = _boards[0].get_path()
	_boards[-1].focus_neighbor_bottom = _boards[-1].get_path()


## Adds a board with the text for `key` that calls `on_press` when pressed.
func _board(key: String, on_press: Callable) -> SignBoard:
	var board: SignBoard = _plank(tr(key), _boards.size())
	board.pressed.connect(on_press)
	_poster.add_child(board)
	_boards.append(board)
	return board


## Board reading `words`, made from the plank for position `plank_index` down the post and
## lit by the page's light.
func _plank(words: String, plank_index: int) -> SignBoard:
	var style_index: int = plank_index % RoomParts.PLANKS.size()
	var light_response: Vector2 = Vector2(PAGE.plank_swing, PAGE.plank_glow)
	var board: SignBoard = SignBoard.new(
		RoomParts.PLANKS[style_index],
		words,
		PAGE.plank_wood[style_index],
		PAGE.plank_nail,
		PAGE.plank_inset,
		light_response
	)
	board.glow().material = _light
	board.set_words_size(PAGE.plank_text)
	# Carving gets deeper as corruption grows; the words stay as dark.
	var wear_fraction: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	var inks: Array[Color] = [PAGE.words_ink, PAGE.carve_shadow, PAGE.carve_catch]
	board.letter(inks, lerpf(PAGE.carve_deep.x, PAGE.carve_deep.y, wear_fraction))
	_takes_focus(board)
	return board


## Makes `control` take focus on hover, so the lit control is the one a key would press.
func _takes_focus(control: Control) -> void:
	control.mouse_entered.connect(control.grab_focus)


## Positions every piece over the painting's banner, cloth and post.
func _place() -> void:
	_word.hang(_poster.box_on_screen(PAGE.name_box))
	if _sticker != null:
		_sticker.stick(_poster.box_on_screen(PAGE.sticker_box))
	_hang_cloth()
	_nail(_boards, _poster.on_screen(PAGE.post_top + Vector2(0.0, PAGE.plank_drop)).y)
	_stand_stamp()


## Places `nailed_boards` down the post from screen y `top`, all one size. The width fits the
## longest words while the screen has room, and is never less than what keeps the words clear
## of the nails and the point.
func _nail(nailed_boards: Array[SignBoard], top: float) -> void:
	var zoom: float = _poster.zoom()
	var board_height: float = roundf(PAGE.plank_height * zoom)
	var board_left: float = (
		_poster.on_screen(PAGE.post_top).x - nailed_boards[0].nail_at(board_height)
	)
	var board_width: float = PAGE.plank_width * zoom
	var min_board_width: float = board_width
	for board: SignBoard in nailed_boards:
		board_width = maxf(board_width, board.width_for(board_height))
		min_board_width = maxf(min_board_width, board.least_width(board_height))
	board_width = maxf(minf(board_width, size.x - PAGE.plank_margin - board_left), min_board_width)
	for index: int in nailed_boards.size():
		var board: SignBoard = nailed_boards[index]
		var row_offset: float = index * (PAGE.plank_height + PAGE.plank_gap) * zoom
		board.position = Vector2(board_left, top + row_offset).round()
		board.size = Vector2(board_width, board_height)


## Positions the family file's card on top of the post: its bottom tucked behind the first
## board and its top under the sun.
func _stand_stamp() -> void:
	if _stamp == null:
		return
	var foot: Vector2 = PAGE.post_top + Vector2(-PAGE.card_left, PAGE.card_tuck)
	_stamp.stand(_poster.on_screen(foot).round(), _poster.on_screen(Vector2(0.0, PAGE.sun_foot)).y)


## Positions the cloth where the painting has it, its lit picture cut to the painted
## silhouette.
func _hang_cloth() -> void:
	var outline: PackedVector2Array = []
	for point: Vector2 in PAGE.cloth:
		outline.append(_poster.on_screen(point))
	var silhouette: Image = ClothSilhouette.of(
		_poster.art, PAGE.cloth, PAGE.cloth_middle, PAGE.cloth_lightness, PAGE.cloth_ink_width
	)
	var cloth_rect: Rect2 = _poster.box_on_screen(Rect2(ClothSilhouette.box_of(PAGE.cloth)))
	_cloth.hang(outline, silhouette, cloth_rect)


## Adds the family file's card if the file has entries; it sits behind the boards.
func _file_card() -> void:
	var entry_count: int = ProfileFile.entries(Saves.profile_service()).size()
	if entry_count > 0:
		_stamp = FileStamp.new(entry_count)
		_poster.add_child(_stamp)
		_poster.move_child(_stamp, 0)


## Shows the notices the app holds (each only once) and clears them from the app.
func _notices() -> void:
	var waiting: Array[SessionNotice] = []
	if not _app.kept_crash.is_empty():
		waiting.append(SessionNotice.kept(_app.kept_crash, _choice))
		_app.kept_crash = ""
	if _app.kept_run:
		waiting.append(SessionNotice.run_kept(_choice))
		_app.kept_run = false
	if _app.run_read != null:
		waiting.append(SessionNotice.run_read(_app.run_read, _choice))
		_app.run_read = null
	if _app.profile_read != null:
		waiting.append(SessionNotice.profile_read(_app.profile_read, _choice))
		_app.profile_read = null
	if not waiting.is_empty():
		_say(waiting)


## Builds a notice's choice as a post board. Boards have no button kind, so `_kind` is ignored.
func _choice(words: String, _kind: String) -> Button:
	_choices += 1
	return _plank(words, _choices - 1)


## Shows the first of `waiting` in place of the boards, and the next when its OK closes it.
## After the last, the boards return and the cloth takes focus.
func _say(waiting: Array[SessionNotice]) -> void:
	_show_post(waiting.is_empty())
	if waiting.is_empty():
		_cloth.grab_focus()
		return
	var notice: SessionNotice = waiting.pop_front()
	notice.heading = CommonsTheme.TITLE
	notice.width = PAGE.notice_width
	notice.dim = Color(BooksNotice.DIM, PAGE.notice_dim)
	notice.hung = _hang_notice
	add_child(notice)
	notice.buttons()[0].pressed.connect(_say.bind(waiting))


## Shows or hides the boards and file card on the post, which a notice replaces.
func _show_post(show_boards: bool) -> void:
	for board: SignBoard in _boards:
		board.visible = show_boards
	if _stamp != null:
		_stamp.visible = show_boards


## Positions a notice on the post: its sheet under the sun at the screen's right margin,
## and its choice boards below it.
func _hang_notice(notice: SessionNotice) -> void:
	var sheet: Control = notice.sheet()
	var sheet_height: float = sheet.get_combined_minimum_size().y
	var sheet_top: float = _poster.on_screen(Vector2(0.0, PAGE.sun_foot)).y
	sheet.position = Vector2(size.x - PAGE.plank_margin - PAGE.notice_width, sheet_top).round()
	sheet.size = Vector2(PAGE.notice_width, sheet_height)
	var choice_boards: Array[SignBoard] = []
	choice_boards.assign(notice.buttons())
	_nail(choice_boards, sheet.position.y + sheet_height + PAGE.plank_gap * _poster.zoom())


## Leaves the page down the road to show screen `screen_id`.
func _show(screen_id: String) -> void:
	var light: Color = RoomLeaving.light()
	_leave(func() -> void: _app.show_screen(screen_id, false, light))


## Leaves the page down the road (once), then calls `show_next`.
func _leave(show_next: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	# Turn off the lighting on the page being left.
	_cloth.put_out()
	for board: SignBoard in _boards:
		board.put_out()
	RoomLeaving.go(self, _poster.on_screen(PAGE.way_out), RoomLeaving.light(), show_next)


## The tutorial replay board, or null if the tutorial has not been played. For tests.
func replay_button() -> Button:
	return _poster.find_child(REPLAY, false, false) as Button


## The demo sticker, or null in the full game. For tests.
func sticker() -> DemoSticker:
	return _sticker


## The family file's card, or null if the file is empty. For tests.
func stamp() -> FileStamp:
	return _stamp


## The game's name lettering. For tests.
func word() -> TitleWord:
	return _word


## The cloth that starts a run. For tests.
func cloth() -> ClothButton:
	return _cloth


## The boards on the post, from the top. For tests.
func boards() -> Array[SignBoard]:
	return _boards


## Seconds from opening until the whole page is in. For tests.
func arrives_in() -> float:
	return _arrives_in


## The poster every piece sits on. For tests.
func poster() -> TitlePoster:
	return _poster


## Animates the page in order: poster, name, cloth, then the boards from the top down
## (cloth, boards and file card only fade).
func _arrive() -> void:
	if UiMotion.reduced():
		return
	var presets: MotionPresets = UiMotion.PRESETS
	UiMotion.settle(_poster)
	var time: float = presets.title_start + presets.title_stagger
	time += _word.press(time)
	time += presets.title_stagger
	UiMotion.enter_at(_cloth, time, true)
	if _sticker != null:
		UiMotion.enter_at(_sticker, time, true)
	time += presets.title_stagger
	if _stamp != null:
		# The card enters with the first board, which holds it.
		UiMotion.enter_at(_stamp, time, true)
	for board: SignBoard in _boards:
		UiMotion.enter_at(board, time, true)
		time += presets.title_board_stagger
	_arrives_in = time - presets.title_board_stagger + presets.enter_time
