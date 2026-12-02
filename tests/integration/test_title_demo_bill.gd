extends GdUnitTestSuite
## The demo's handbill on the title (ADR 0045). Only the one-Year demo is a demo, so only
## there does the title say so: a small sheet of card stock pasted in the poster's sky,
## printed in ink, foxed as every sheet is. The full game's title has none. It is not a
## control, and at every text size and in both windows it covers nothing and nothing
## covers it: not the name, the cloth, a board, the family's file, a notice or a face.

const PAGE: TitlePage = TitlePoster.PAGE
const KEPT: String = "user://crashes/2000-01-01T00.00.00"
## The least the bill keeps clear of the screen's edge and of the banner's cord, in pixels.
const CLEAR: float = 4.0
## The furthest right the bill may reach, down the painting: short of where the hands
## reach into the sky at the last stage.
const HANDS: float = 600.0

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


func _show(demo: bool) -> TitleScreen:
	_app.demo = demo
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## The demo's title carries the bill, and the full game's does not.
func test_the_bill_is_on_the_demos_title_and_not_the_full_games() -> void:
	var full: TitleScreen = await _show(false)
	assert_object(full.bill()).is_null()
	assert_array(full.find_children("*", "DemoBill", true, false)).is_empty()
	var demo: TitleScreen = await _show(true)
	assert_object(demo.bill()).is_not_null()
	assert_bool(demo.bill().is_visible_in_tree()).is_true()
	assert_object(demo.bill().get_parent()).is_same(demo.poster())


## It is paper with printed type: the table's own words, set through the text size, in
## ink with no halo, on a sheet that is foxed at stage 0 and worse at every stage. It is
## pasted a little off level. And it is no control: the focus and the pointer pass it by.
func test_the_bill_is_a_printed_sheet_and_not_a_control() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var title: TitleScreen = await _show(true)
		var bill: DemoBill = title.bill()
		assert_array(bill.words()).is_equal(
			PackedStringArray([tr("title.demo.heading"), tr("title.demo.line")])
		)
		assert_str(tr("title.demo.heading")).is_not_equal("title.demo.heading")
		assert_str(tr("title.demo.line")).is_not_equal("title.demo.line")
		assert_vector(bill.words_px()).is_equal(
			Vector2i(TextSize.px(PAGE.bill_sizes.x), TextSize.px(PAGE.bill_sizes.y))
		)
		for printed: Node in bill.find_children("*", "Label", true, false):
			assert_int((printed as Label).get_theme_constant("outline_size")).is_equal(0)
			assert_float((printed as Label).get_theme_color("font_color").get_luminance()).is_less(
				0.2
			)
		assert_object(bill).is_instanceof(AgedSheet)
		# Its words keep inside the sheet's printed border, as every sheet's do, each on
		# one line with the full stop on the paper.
		var words: Rect2 = bill.column().get_rect()
		var edge: float = AgedSheet.PADDING - 0.5
		assert_float(minf(words.position.x, words.position.y)).is_greater_equal(edge)
		assert_float(bill.size.x - words.end.x).is_greater_equal(edge)
		assert_float(bill.size.y - words.end.y).is_greater_equal(edge)
		for printed: Node in bill.find_children("*", "Label", true, false):
			assert_int((printed as Label).get_line_count()).is_equal(1)
			assert_float((printed as Label).size.x).is_less_equal(words.size.x + 0.5)
		assert_int(bill.focus_mode).is_equal(Control.FOCUS_NONE)
		assert_int(bill.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
		assert_float(absf(bill.rotation_degrees)).is_between(1.0, 5.0)
		assert_float(bill.rotation_degrees).is_equal_approx(PAGE.bill_lean, 0.001)
		assert_bool(title.cloth().has_focus()).is_true()


## At every text size and in both windows, with the family's file on the post, the bill
## lies whole on the screen in the sky over the banner, above its cord and left of where
## the hands reach in, and touches nothing else on the page: not the name, the cloth, a
## board, the file's card or a face.
func test_the_bill_covers_nothing_and_nothing_covers_it() -> void:
	_file_an_entry()
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var where: String = "text size %d at %s" % [level, screen_size]
			var title: TitleScreen = await _show(true)
			var poster: TitlePoster = title.poster()
			var lies: Rect2 = _lies(title, where)
			var others: Dictionary[String, Rect2] = {
				"the name": title.word().get_global_rect(),
				"the cloth": title.cloth().get_global_rect(),
			}
			assert_object(title.stamp()).override_failure_message(where).is_not_null()
			for corner: Vector2 in title.stamp().corners_on_screen():
				others["the file's card at %s" % corner] = Rect2(corner, Vector2.ONE)
			for board: SignBoard in title.boards():
				others["the board %s" % board.text] = board.get_global_rect()
			for index: int in PAGE.faces.size():
				others["face %d" % index] = poster.box_on_screen(PAGE.faces[index])
			_none_touch(lies, others, where)


## A notice hung on the post does not reach the bill either: not its sheet, and not the
## boards its choices are.
func test_a_notice_does_not_reach_the_bill() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var where: String = "text size %d at %s" % [level, screen_size]
			_app.kept_crash = KEPT
			var title: TitleScreen = await _show(true)
			var notice: SessionNotice = null
			for child: Node in title.get_children():
				notice = child as SessionNotice if child is SessionNotice else notice
			assert_object(notice).override_failure_message(where).is_not_null()
			var others: Dictionary[String, Rect2] = {"the notice": notice.sheet().get_global_rect()}
			for choice: Button in notice.buttons():
				others["the choice %s" % choice.text] = choice.get_global_rect()
			_none_touch(_lies(title, where), others, where)
			notice.free()


## The box the bill's four corners span on the screen, once each corner is seen to lie on
## the screen, over the banner's cord and left of where the hands reach in.
func _lies(title: TitleScreen, where: String) -> Rect2:
	var poster: TitlePoster = title.poster()
	var corners: PackedVector2Array = title.bill().corners_on_screen()
	var spans: Rect2 = Rect2(corners[0], Vector2.ZERO)
	var screen: Rect2 = get_tree().root.get_visible_rect().grow(-CLEAR)
	var cloth_top: Vector3 = poster.line_on_screen(PAGE.banner_top)
	for corner: Vector2 in corners:
		spans = spans.expand(corner)
		var said: String = "%s: a corner at %s" % [where, corner]
		assert_bool(screen.has_point(corner)).override_failure_message(said).is_true()
		var cord: float = Sag.y(cloth_top, corner.x) - PAGE.cord_rise * poster.zoom()
		assert_float(cord - corner.y).override_failure_message(said).is_greater_equal(CLEAR)
		assert_float(corner.x).override_failure_message(said).is_less(
			poster.on_screen(Vector2(HANDS, 0.0)).x
		)
	return spans


func _none_touch(lies: Rect2, others: Dictionary[String, Rect2], where: String) -> void:
	for other: String in others:
		var said: String = (
			"%s: the bill at %s lies on %s at %s" % [where, lies, other, others[other]]
		)
		assert_bool(lies.intersects(others[other])).override_failure_message(said).is_false()


func _file_an_entry() -> void:
	var entry: FileEntry = FileEntry.new()
	entry.detector = FileEntry.SEAL
	entry.run_id = "1-2"
	entry.generation = 2
	entry.year = 3
	entry.quota = 7
	entry.key = "a"
	var data: ProfileData = ProfileData.new()
	data.file.append(entry)
	Profile.write(Saves.profile_service(), data)
