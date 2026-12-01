extends GdUnitTestSuite
## A notice on the title (ADR 0045) at every text size and both windows: it is nailed to
## the signpost in the boards' place, its sheet under the sun and its choices boards down
## the post under it, so the name and the line under it stand whole over a lighter dim
## and stay the loudest thing on the page; its heading is the theme's title, its folder
## is typed, no face is covered, and the boards come back when it is read.

## A folder named as the game names one, under the deepest user folder a player may have.
const KEPT: String = "user://crashes/2000-01-01T00.00.00"
const PAGE: TitlePage = TitlePoster.PAGE
## How far two edges that should meet may differ, in pixels.
const EVEN: float = 1.5

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	get_tree().root.size = ClipCheck.SIZES[0]
	Settings.set_value("reduced_motion", true)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


## The title with the notice of a session that did not close over it.
func _show() -> TitleScreen:
	_app.kept_crash = KEPT
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	await await_idle_frame()
	return title


func _notice(title: TitleScreen) -> SessionNotice:
	for child: Node in title.get_children():
		if child is SessionNotice:
			return child
	return null


func _label(notice: SessionNotice, words: String) -> Label:
	for node: Node in notice.find_children("*", "Label", true, false):
		if (node as Label).text == words:
			return node
	return null


func test_a_notice_hangs_on_the_post_under_the_name() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var title: TitleScreen = await _show()
			var notice: SessionNotice = _notice(title)
			var poster: TitlePoster = title.poster()
			var where: String = "text size %d at %s" % [level, screen_size]
			var screen: Rect2 = get_tree().root.get_visible_rect()
			var sheet: Rect2 = notice.sheet().get_global_rect()
			(
				assert_bool(screen.grow(ClipCheck.SLACK).encloses(sheet))
				. override_failure_message(where + ": sheet %s" % sheet)
				. is_true()
			)
			assert_float(sheet.size.x).is_equal(PAGE.notice_width)
			assert_float(sheet.end.x).is_equal_approx(screen.end.x - PAGE.plank_margin, EVEN)
			var sun: float = poster.on_screen(Vector2(0.0, PAGE.sun_foot)).y
			assert_float(sheet.position.y).override_failure_message(where).is_greater_equal(
				sun - EVEN
			)
			# The name and the line under it stand whole: the sheet lies on neither.
			var named: Rect2 = title.word().get_global_rect()
			var lined: Rect2 = title.line().get_global_rect()
			assert_bool(sheet.intersects(named)).override_failure_message(where).is_false()
			assert_bool(sheet.intersects(lined)).override_failure_message(where).is_false()
			# The choices are boards nailed down the post under the sheet.
			var post: float = poster.on_screen(PAGE.post_top).x
			assert_float(post).override_failure_message(where).is_between(
				sheet.position.x, sheet.end.x
			)
			var under: float = sheet.end.y
			var choices: Array[Button] = notice.buttons()
			assert_int(choices.size()).is_equal(2)
			for choice: Button in choices:
				var said: String = "%s: %s" % [where, choice.text]
				assert_object(choice).override_failure_message(said).is_instanceof(SignBoard)
				var board: SignBoard = choice as SignBoard
				var box: Rect2 = board.get_global_rect()
				(
					assert_bool(screen.grow(ClipCheck.SLACK).encloses(box))
					. override_failure_message(said + ": %s" % box)
					. is_true()
				)
				var nails: float = box.position.x + board.nail_at(box.size.y)
				assert_float(absf(nails - post)).override_failure_message(said).is_less(EVEN)
				assert_float(box.position.y).override_failure_message(said).is_greater(under)
				under = box.end.y
				var span: Vector2 = board.words_span()
				var first: Vector2 = (choices[0] as SignBoard).words_span()
				assert_float(span.x + span.y).is_equal_approx(first.x + first.y, 0.02)
				for face: Rect2 in PAGE.faces:
					var on_face: bool = box.intersects(poster.box_on_screen(face))
					assert_bool(on_face).override_failure_message(said).is_false()
			for face: Rect2 in PAGE.faces:
				var on_face: bool = sheet.intersects(poster.box_on_screen(face))
				assert_bool(on_face).override_failure_message(where).is_false()
			notice.free()


## The notice's heading stands under the game's name: the theme's title, in ink, at well
## under half the name's size, over a dim lighter than the game's other notices have. Its
## folder is typed. While it is up, what hangs on the post is out of sight.
func test_the_heading_stands_under_the_name_and_the_folder_is_typed() -> void:
	_app.new_run(5311)
	var title: TitleScreen = await _show()
	var notice: SessionNotice = _notice(title)
	var heading: Label = _label(notice, tr("session.kept.title"))
	assert_str(heading.theme_type_variation).is_equal(CommonsTheme.TITLE)
	var px: int = heading.get_theme_font_size("font_size")
	assert_float(float(px)).is_less(PAGE.name_box.size.y * 0.25)
	assert_int(px).is_greater(notice.buttons()[0].get_theme_font_size("font_size"))
	var folder: Label = _label(notice, ProjectSettings.globalize_path(KEPT))
	assert_object(folder.get_theme_font("font")).is_same(ScreenKit.TYPEWRITER)
	var shade: ColorRect = notice.find_children("*", "ColorRect", false, false)[0]
	assert_float(shade.color.a).is_equal_approx(PAGE.notice_dim, 0.001)
	assert_float(shade.color.a).is_less(BooksNotice.DIM.a)
	for board: SignBoard in title.boards():
		assert_bool(board.visible).override_failure_message(board.text).is_false()


## A folder's path breaks after a separator and never inside a name, at every text size,
## and is typed at the body's own size, so the sheet holds three sizes of type.
func test_the_folders_path_breaks_at_its_separators() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var title: TitleScreen = await _show()
		var notice: SessionNotice = _notice(title)
		var folder: Label = _label(notice, ProjectSettings.globalize_path(KEPT))
		assert_int(folder.get_line_count()).is_greater(1)
		var row: float = folder.get_character_bounds(0).position.y
		for index: int in range(1, folder.text.length()):
			var bounds: Rect2 = folder.get_character_bounds(index)
			if bounds.position.y > row + 1.0:
				var last: String = folder.text[index - 1]
				var said: String = "text size %d: broken after '%s' at %d" % [level, last, index]
				assert_bool(last in ["/", "\\", " "]).override_failure_message(said).is_true()
				row = bounds.position.y
		var sizes: Dictionary[int, bool] = {}
		for node: Node in notice.find_children("*", "Label", true, false):
			sizes[(node as Label).get_theme_font_size("font_size")] = true
		for choice: Button in notice.buttons():
			sizes[choice.get_theme_font_size("font_size")] = true
		assert_int(sizes.size()).override_failure_message(str(sizes.keys())).is_less_equal(3)
		notice.free()


## The first choice has the focus and is lit, one choice is lit at a time, and when the
## notice is read the boards come back and the cloth takes the focus.
func test_the_boards_come_back_when_the_notice_is_read() -> void:
	var title: TitleScreen = await _show()
	var notice: SessionNotice = _notice(title)
	var ok: SignBoard = notice.buttons()[0] as SignBoard
	var open: SignBoard = notice.buttons()[1] as SignBoard
	assert_bool(ok.has_focus()).is_true()
	assert_bool(ok.glow().lit()).is_true()
	assert_bool(open.glow().lit()).is_false()
	assert_object(ok.glow().material).is_same(title.boards()[0].glow().material)
	await TestInput.point_at(self, open)
	assert_bool(open.has_focus()).is_true()
	assert_bool(open.glow().lit()).is_true()
	assert_bool(ok.glow().lit()).is_false()
	await TestInput.tap_key(self, KEY_UP)
	assert_bool(ok.has_focus()).is_true()
	await TestInput.tap_key(self, KEY_ENTER)
	await await_idle_frame()
	assert_bool(is_instance_valid(notice)).is_false()
	for board: SignBoard in title.boards():
		assert_bool(board.visible).override_failure_message(board.text).is_true()
	assert_bool(title.cloth().has_focus()).is_true()
