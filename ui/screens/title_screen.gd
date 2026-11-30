class_name TitleScreen
extends Control
## The title, built as the poster it is (ADR 0044): every control is a thing painted in the
## picture. The game's name is lettered on the red banner the crowd carries, with the line
## under it; New Run is the cream cloth two of them hold up; and the rest are arrow boards
## nailed down a signpost at the roadside, pointing to the village: Continue while a run is
## saved, the collection, the village's history, the arrival again once the profile has
## finished or skipped it (ADR 0026), the settings, the credits and Quit. Every way on but
## Quit is left down the road (RoomLeaving).
## While the family's file holds an entry, its stamp stands at the right edge under the
## sun (ADR 0022). Notices over the page say what the player must know of their files
## (ADR 0037): where the files of a session that did not close were copied, that a finished
## run the profile could not record kept its save, and that the run save or the family's
## history was restored from its backup or could not be loaded.
## The page arrives in order and is whole in about a second and a half: the poster is laid
## down, the name is pressed letter by letter (TitleWord, the page's one moment), then the
## line under it, the cloth, and the boards from the top down, which only fade. Every
## control takes a press from the first frame.

## Where things are on the poster, and how the page is lettered.
const PAGE: TitlePage = TitlePoster.PAGE
## The name of the Replay the arrival board, for tests.
const REPLAY: String = "ReplayArrival"

var _app: App
var _poster: TitlePoster = null
var _stamp: FileStamp = null
var _word: TitleWord = null
var _line: BannerLine = null
var _cloth: ClothButton = null
var _boards: Array[SignBoard] = []
## What every lit thing on the page glows with: the room's glow in the page's own light.
var _light: ShaderMaterial = ShaderMaterial.new()
## Seconds from opening until the last piece is in; 0 under reduced motion.
var _arrives_in: float = 0.0
## True once the page is being left, which happens once.
var _leaving: bool = false


## Builds the title and starts its arrival; call once when the screen is served.
func open(app: App) -> void:
	_app = app
	# The title reads the art's stage afresh, as a run's start does (ADR 0025).
	ArtStages.latch(Saves.profile_service())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_poster = TitlePoster.new()
	add_child(_poster)
	_word = TitleWord.new(tr("game.title"), TextSize.px(PAGE.name_size))
	_line = BannerLine.new(tr("title.subtitle"), TextSize.px(PAGE.line_size))
	_light.shader = RoomGlow.SHADER
	_light.set_shader_parameter("glow", PAGE.glow_color)
	_cloth = ClothButton.new(tr("title.new_run"), PAGE.cloth_size, PAGE.cloth_glow)
	_cloth.pressed.connect(_show.bind(ScreenId.RUN_SETUP))
	_light_one(_cloth, _cloth.glow())
	for piece: Control in [_word, _line, _cloth] as Array[Control]:
		_poster.add_child(piece)
	_nail_boards()
	_poster.resized.connect(_place)
	_place()
	_arrive()
	_cloth.grab_focus()
	_notices()


## The boards down the post, in order: Continue while a run is saved, the collection, the
## history, the arrival again once it has been played, the settings, the credits and Quit.
func _nail_boards() -> void:
	if _app.has_saved_run():
		_board("title.continue", func() -> void: _leave(_app.resume_to_screen))
	_board("title.collection", _show.bind(ScreenId.COLLECTION))
	_board("title.history", _show.bind(ScreenId.VILLAGE_HISTORY))
	if ProfileSeen.has(Saves.profile_service(), ProfileSeen.TUTORIAL):
		# The arrival again (ADR 0026). It is never saved and ends at the title, so a
		# saved run and the profile are left as they were.
		var replay: SignBoard = _board(
			"title.replay_arrival", func() -> void: _leave(_app.arrival.start.bind(true))
		)
		replay.name = REPLAY
	_board("title.settings", _show.bind(ScreenId.SETTINGS))
	_board("title.credits", _show.bind(ScreenId.CREDITS))
	_board("title.quit", func() -> void: get_tree().quit())
	# The keys and the pad go from the cloth to the post and down it, and back.
	var before: Control = _cloth
	for board: SignBoard in _boards:
		board.focus_neighbor_left = _cloth.get_path()
		board.focus_neighbor_top = before.get_path()
		before.focus_neighbor_bottom = board.get_path()
		before = board
	_cloth.focus_neighbor_right = _boards[0].get_path()
	_boards[-1].focus_neighbor_bottom = _boards[-1].get_path()


## Nails one more board to the post, lettered with a string and doing act when pressed.
func _board(key: String, act: Callable) -> SignBoard:
	var shape: Vector4 = Vector4(
		PAGE.plank_nail, PAGE.plank_blunt, PAGE.plank_point, PAGE.plank_rise
	)
	var plank: String = RoomParts.PLANKS[_boards.size() % RoomParts.PLANKS.size()]
	var answer: Vector2 = Vector2(PAGE.plank_swing, PAGE.plank_glow)
	var board: SignBoard = SignBoard.new(plank, tr(key), shape, PAGE.plank_inset, answer)
	board.pressed.connect(act)
	_light_one(board, board.glow())
	_poster.add_child(board)
	_boards.append(board)
	return board


## One thing on the page is lit at a time: a control glows in the page's light, and takes
## the focus when the pointer comes to it, so what is lit is what a key would press.
func _light_one(control: Control, glow: RoomGlow) -> void:
	glow.material = _light
	control.mouse_entered.connect(control.grab_focus)


## Sets every piece where the painting's banner, cloth and post lie on this screen.
func _place() -> void:
	_hang_lettering()
	_hang_cloth()
	var zoom: float = _poster.zoom()
	var tall: float = roundf(PAGE.plank_height * zoom)
	var wide: float = PAGE.plank_width * zoom
	for board: SignBoard in _boards:
		wide = maxf(wide, board.width_for(tall))
	var top: Vector2 = _poster.on_screen(PAGE.post_top + Vector2(0.0, PAGE.plank_drop))
	for index: int in _boards.size():
		var board: SignBoard = _boards[index]
		var down: float = index * (PAGE.plank_height + PAGE.plank_gap) * zoom
		board.position = Vector2(top.x - board.nail_at(tall), top.y + down).round()
		board.size = Vector2(wide, tall)
	_stand_stamp()


## The family's file's stamp, under the sun and inside the screen's right margin.
func _stand_stamp() -> void:
	if _stamp == null:
		return
	var middle: Vector2 = _poster.on_screen(PAGE.stamp_middle)
	middle.x = minf(middle.x, size.x - FileStamp.MARGIN - FileStamp.SIDE / 2.0)
	_stamp.stand(middle)


## The name and the line under it, one over the other a little over the middle of the
## banner's cloth and hanging as it sags. The line is set as large as the chosen text size
## asks while the two stand clear inside the cloth, and never under Standard.
func _hang_lettering() -> void:
	var top: Vector3 = _poster.line_on_screen(PAGE.banner_top)
	var foot: Vector3 = _poster.line_on_screen(PAGE.banner_foot)
	var left: float = _poster.on_screen(Vector2(PAGE.banner_span.x, 0.0)).x
	var right: float = _poster.on_screen(Vector2(PAGE.banner_span.y, 0.0)).x
	var across: float = (left + right) / 2.0
	var middle: Vector3 = Sag.lowered((top + foot) / 2.0, -PAGE.banner_rise)
	var fits: Callable = func(px: int) -> bool:
		var wide: float = _line.width_at(px)
		var line_ink: float = ScreenKit.CAPITALS * px + BannerLine.OUTLINE / 2.0
		return wide <= right - left and _stands_clear(middle, line_ink, across, wide)
	_line.px = TextSize.fit(PAGE.line_size, PAGE.line_size, fits)
	var hung: Array[Vector3] = _lines(middle, _line.ink_height())
	_word.hang(hung[0], across)
	_line.hang(hung[1], across)


## The line the name's letters stand on and the line the words under it stand on, for
## words whose ink is line_ink tall: the two one over the other about middle.
func _lines(middle: Vector3, line_ink: float) -> Array[Vector3]:
	var stack: float = _word.ink_height() + PAGE.line_gap + line_ink
	return [
		Sag.lowered(middle, (_word.ink_height() - stack) / 2.0),
		Sag.lowered(middle, (stack - line_ink) / 2.0)
	]


## True when the name and words under it, line_ink tall and wide across, both about across
## and one over the other about middle, stand banner_clear inside the cloth: every letter
## of the name under the rope, by its own head, and both ends of the words over the gold
## band.
func _stands_clear(middle: Vector3, line_ink: float, across: float, wide: float) -> bool:
	var top: Vector3 = _poster.line_on_screen(PAGE.banner_top)
	var foot: Vector3 = _poster.line_on_screen(PAGE.banner_foot)
	var lines: Array[Vector3] = _lines(middle, line_ink)
	var start: float = across - _word.get_minimum_size().x / 2.0
	for letter: int in _word.text.length():
		var x: float = start + _word.letter_middle(letter)
		if Sag.y(lines[0], x) - _word.reach_over(letter) - Sag.y(top, x) < PAGE.banner_clear:
			return false
	for x: float in [across - wide / 2.0, across + wide / 2.0] as Array[float]:
		if Sag.y(foot, x) - Sag.y(lines[1], x) - line_ink / 2.0 < PAGE.banner_clear:
			return false
	return true


## The cloth where the painting has it: each point of its outline swells up or down from
## the cloth's middle, less the nearer it is to a hand that holds the cloth, and its glow
## is out at each hand.
func _hang_cloth() -> void:
	var zoom: float = _poster.zoom()
	var extent: Vector2 = _poster.art.get_size()
	var outline: PackedVector2Array = []
	var shares: PackedVector2Array = []
	var reach: PackedVector2Array = []
	var shows: PackedFloat32Array = []
	for point: Vector2 in PAGE.cloth:
		var near: float = INF
		for held: Vector2 in PAGE.cloth_held:
			near = minf(near, point.distance_to(held))
		var free: float = smoothstep(PAGE.swell_reach.x, PAGE.swell_reach.y, near)
		var dark: float = near
		for arm: Vector2 in PAGE.cloth_arms:
			dark = minf(dark, point.distance_to(arm))
		shows.append(smoothstep(PAGE.glow_hand.x, PAGE.glow_hand.y, dark))
		outline.append(_poster.on_screen(point))
		shares.append(point / extent)
		# Up from the cloth's top and down from its foot, by as much as the point lies
		# over or under its middle: its sides, where an arm is beside it, stay put.
		var rise: float = PAGE.cloth_middle.direction_to(point).y
		reach.append(Vector2(0.0, rise * PAGE.swell * free * zoom))
	var calm: Vector2 = _poster.on_screen(PAGE.cloth_middle)
	_cloth.hang(_poster.art, outline, shares, reach, shows, calm, PAGE.cloth_lean)


## The family's file's stamp while it holds an entry, and the notices the app holds for
## the player, each said once and taken from the app as it is.
func _notices() -> void:
	var filed: int = ProfileFile.entries(Saves.profile_service()).size()
	if filed > 0:
		_stamp = FileStamp.new(filed)
		add_child(_stamp)
		_stand_stamp()
	var waiting: Array[SessionNotice] = []
	if not _app.kept_crash.is_empty():
		waiting.append(SessionNotice.kept(_app.kept_crash))
		_app.kept_crash = ""
	if _app.kept_run:
		waiting.append(SessionNotice.run_kept())
		_app.kept_run = false
	if _app.run_read != null:
		waiting.append(SessionNotice.run_read(_app.run_read))
		_app.run_read = null
	if _app.profile_read != null:
		waiting.append(SessionNotice.profile_read(_app.profile_read))
		_app.profile_read = null
	if not waiting.is_empty():
		_say(waiting)


## Shows the first notice waiting over the page, and the next when its OK closes it, so
## each is read before the page; the cloth takes the focus after the last.
func _say(waiting: Array[SessionNotice]) -> void:
	if waiting.is_empty():
		_cloth.grab_focus()
		return
	var shown: SessionNotice = waiting.pop_front()
	add_child(shown)
	shown.buttons()[0].pressed.connect(_say.bind(waiting))


## Leaves down the road for another screen.
func _show(screen_id: String) -> void:
	var light: Color = RoomLeaving.light()
	_leave(func() -> void: _app.show_screen(screen_id, false, light))


## Leaves the page down the road, once, and then serves what comes next.
func _leave(serve: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	# Nothing is lit on a page that is being left.
	_cloth.put_out()
	for board: SignBoard in _boards:
		board.put_out()
	RoomLeaving.go(self, _poster.on_screen(PAGE.way_out), RoomLeaving.light(), serve)


## The Replay the arrival board, or null when there is no arrival to replay. For tests.
func replay_button() -> Button:
	return _poster.find_child(REPLAY, false, false) as Button


## The family's file's stamp, or null while the file is empty. For tests.
func stamp() -> FileStamp:
	return _stamp


## The game's name. For tests.
func word() -> TitleWord:
	return _word


## The line under the name. For tests.
func line() -> BannerLine:
	return _line


## The cloth that starts a run. For tests.
func cloth() -> ClothButton:
	return _cloth


## The boards on the post, from the top. For tests.
func boards() -> Array[SignBoard]:
	return _boards


## Seconds from opening until the whole page is in. For tests.
func arrives_in() -> float:
	return _arrives_in


## The poster every piece is set on. For tests.
func poster() -> TitlePoster:
	return _poster


## Brings the page in, in order: the poster is laid down, the name pressed, and the line,
## the cloth and the boards only fade, the boards close on one another down the post.
func _arrive() -> void:
	if UiMotion.reduced():
		return
	var presets: MotionPresets = UiMotion.PRESETS
	UiMotion.settle(_poster)
	var at: float = presets.title_start + presets.title_stagger
	at += _word.press(at)
	for piece: Control in [_line, _cloth] as Array[Control]:
		at += presets.title_stagger
		UiMotion.enter_at(piece, at, true)
	at += presets.title_stagger
	for board: SignBoard in _boards:
		UiMotion.enter_at(board, at, true)
		at += presets.title_board_stagger
	_arrives_in = at - presets.title_board_stagger + presets.enter_time
