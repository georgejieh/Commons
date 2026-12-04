extends GdUnitTestSuite
## The demo's sticker on the title (ADR 0045). Only the one-Year demo is a demo, so only
## there does the title say so: a round street sticker stuck over the poster's sun, a
## painted sheet with the table's words set on it as type. The full game's title has
## none. It is not a control. Its words keep to the flat field every stage leaves whole,
## with their ink's middle on the sticker's middle, and are read at every stage. It
## covers the sun and nothing else at every text size and in both windows, and from the
## stage the sun is an eye it is torn, so the eye looks out past it.

const PAGE: TitlePage = TitlePoster.PAGE
const KEPT: String = "user://crashes/2000-01-01T00.00.00"
## The stages the sticker's sheet is painted for, and the last.
const STAGES: Array[int] = [0, 4, 7, 9]
## The sun's disc, down the painting: its middle and its radius.
const SUN: Vector3 = Vector3(1350.0, 178.0, 118.0)
## The light in the eye's iris at the stages the sun is an eye, down the painting.
const IRIS: Vector2 = Vector2(1428.0, 109.0)
## The banner's pole at its right end, down the painting: its knob and the knot under
## it, and the tassels that hang from the knot.
const POLE: Array[Rect2] = [Rect2(1150.0, 128.0, 44.0, 72.0), Rect2(1130.0, 200.0, 86.0, 220.0)]
## The least the sticker and its shadow keep clear of everything else on the page, and
## of a notice's sheet, which hangs from the row under the sun: in pixels.
const CLEAR: Vector2 = Vector2(4.0, 1.0)
## How far the middle of the words' ink may lie from the sticker's middle, in pixels.
const TRUE: float = 1.0
## What the words reach against the paint under them: through three quarters of every
## row's ground, and through nine tenths of it. The rest is scuffs as pale as the ink.
const READ: Vector2 = Vector2(4.5, 3.0)
## How many points of a row's ink are read against the sheet, across and down.
const POINTS: Vector2i = Vector2i(24, 6)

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


## The demo's title carries the sticker, and the full game's does not.
func test_the_sticker_is_on_the_demos_title_and_not_the_full_games() -> void:
	var full: TitleScreen = await _show(false)
	assert_object(full.sticker()).is_null()
	assert_array(full.find_children("*", "DemoSticker", true, false)).is_empty()
	var demo: TitleScreen = await _show(true)
	assert_object(demo.sticker()).is_not_null()
	assert_bool(demo.sticker().is_visible_in_tree()).is_true()
	assert_object(demo.sticker().get_parent()).is_same(demo.poster())


## It is a sheet with type on it: the table's own words, each size from the text size and
## never under Standard, broken at the same words at every size and in both windows, and
## stuck a few degrees off level. And it is no control: the focus and the pointer pass it.
func test_the_sticker_is_type_on_a_sheet_and_not_a_control() -> void:
	var broken: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var where: String = "text size %d at %s" % [level, screen_size]
			var title: TitleScreen = await _show(true)
			var sticker: DemoSticker = title.sticker()
			var words: PackedStringArray = [tr("title.demo.heading"), tr("title.demo.line")]
			assert_array(sticker.words()).is_equal(words)
			assert_str(words[0]).is_not_equal("title.demo.heading")
			assert_str(words[1]).is_not_equal("title.demo.line")
			assert_str(sticker.accessibility_name).is_equal(" ".join(words))
			var px: Vector2i = sticker.words_px()
			for which: int in 2:
				var base: int = PAGE.sticker_sizes[which]
				assert_int(px[which]).override_failure_message(where).is_between(
					base, TextSize.px(base)
				)
			# The heading is the larger, and at Standard both are whole.
			assert_int(px.x).override_failure_message(where).is_greater(px.y)
			if level == 0:
				assert_vector(px).override_failure_message(where).is_equal(PAGE.sticker_sizes)
			var rows: PackedStringArray = sticker.rows()
			assert_str(" ".join(rows)).is_equal(" ".join(words))
			assert_int(rows.size()).override_failure_message(where).is_equal(4)
			broken = rows if broken.is_empty() else broken
			assert_array(rows).override_failure_message(where).is_equal(broken)
			assert_int(sticker.focus_mode).is_equal(Control.FOCUS_NONE)
			assert_int(sticker.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
			assert_float(absf(PAGE.sticker_lean)).is_between(2.0, 8.0)
			assert_bool(title.cloth().has_focus()).is_true()
	# It grows with the text size where its field has the room: its line does.
	Settings.set_value(TextSize.SETTING, TextSize.count() - 1)
	get_tree().root.size = ClipCheck.SIZES[0]
	var largest: TitleScreen = await _show(true)
	assert_int(largest.sticker().words_px().y).is_greater(PAGE.sticker_sizes.y)


## At every stage, text size and window, every row of the words lies on the sticker's
## flat field: on the sheet where it is whole, within its border, and read against the
## paint under it. The middle of the words' ink is the sticker's middle.
func test_the_words_sit_true_on_the_flat_field_at_every_stage() -> void:
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		var sheet: Image = RoomKit.art(RoomParts.STICKER).get_image()
		for level: int in TextSize.count():
			Settings.set_value(TextSize.SETTING, level)
			for screen_size: Vector2i in ClipCheck.SIZES:
				get_tree().root.size = screen_size
				var where: String = "stage %d, text size %d at %s" % [stage, level, screen_size]
				var title: TitleScreen = await _show(true)
				_reads(title.sticker(), sheet, where)
				_centred(title.sticker(), where)


## At every text size and in both windows, with the family's file on the post, the
## sticker lies whole on the screen over the sun's disc, which it covers, and touches
## nothing else on the page: not the name, the banner's pole or tassels, the cloth, a
## board, the file's card or a face.
func test_the_sticker_covers_the_sun_and_nothing_else() -> void:
	_file_an_entry()
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var where: String = "text size %d at %s" % [level, screen_size]
			var title: TitleScreen = await _show(true)
			var poster: TitlePoster = title.poster()
			var disc: Vector3 = _round(title)
			var screen: Rect2 = get_tree().root.get_visible_rect()
			(
				assert_bool(screen.encloses(title.sticker().get_global_rect()))
				. override_failure_message(where)
				. is_true()
			)
			var sun: Vector2 = poster.on_screen(Vector2(SUN.x, SUN.y))
			var covered: float = sun.distance_to(Vector2(disc.x, disc.y)) + SUN.z * poster.zoom()
			assert_float(covered).override_failure_message(where).is_less_equal(disc.z)
			var others: Dictionary[String, Rect2] = {
				"the name": title.word().get_global_rect(),
				"the cloth": title.cloth().get_global_rect(),
				"the banner's pole": poster.box_on_screen(POLE[0]),
				"the banner's tassels": poster.box_on_screen(POLE[1]),
			}
			assert_object(title.stamp()).override_failure_message(where).is_not_null()
			for corner: Vector2 in title.stamp().corners_on_screen():
				others["the file's card at %s" % corner] = Rect2(corner, Vector2.ZERO)
			for board: SignBoard in title.boards():
				others["the board %s" % board.text] = board.get_global_rect()
			for index: int in PAGE.faces.size():
				others["face %d" % index] = poster.box_on_screen(PAGE.faces[index])
			_none_touch(disc, others, CLEAR.x, where)


## A notice hung on the post does not reach the sticker either: not its sheet, and not
## the boards its choices are.
func test_a_notice_does_not_reach_the_sticker() -> void:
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
			_none_touch(_round(title), others, CLEAR.y, where)
			notice.free()


## The sheet wears with the stage: whole over the sun while the sun is a sun, and from
## the stage the sun is an eye, torn away over the eye's iris, so the eye looks out past
## it and is not hidden flat. Each painted stage is its own sheet.
func test_the_sheet_wears_and_is_torn_where_the_eye_looks_out() -> void:
	var from: Vector2 = (IRIS - PAGE.sticker_box.position) / PAGE.sticker_box.size
	var sheets: Array[Image] = []
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		var sheet: Image = RoomKit.art(RoomParts.STICKER).get_image()
		var iris: Vector2i = Vector2i(from * Vector2(sheet.get_size()))
		var said: String = "stage %d" % stage
		var shown: float = _clear_share(sheet)
		if stage < BowlGrime.EYE_STAGE:
			assert_float(sheet.get_pixelv(iris).a).override_failure_message(said).is_equal(1.0)
			assert_float(shown).override_failure_message(said).is_less(0.01)
		else:
			assert_float(sheet.get_pixelv(iris).a).override_failure_message(said).is_equal(0.0)
			assert_float(shown).override_failure_message(said).is_between(0.05, 0.3)
		sheets.append(sheet)
	assert_bool(sheets[0].get_data() == sheets[1].get_data()).is_false()
	assert_bool(sheets[1].get_data() == sheets[2].get_data()).is_false()
	# A hard little shadow lies under it, down and to the right.
	assert_float(PAGE.sticker_shadow.x).is_between(1.0, 6.0)
	assert_float(PAGE.sticker_shadow.y).is_between(1.0, 6.0)
	assert_float(PAGE.sticker_shadow.z).is_between(0.3, 0.7)


## The share of the sticker's round that a sheet leaves clear.
func _clear_share(sheet: Image) -> float:
	var middle: Vector2 = Vector2(sheet.get_size()) / 2.0
	var within: int = 0
	var clear: int = 0
	for y: int in sheet.get_height():
		for x: int in sheet.get_width():
			if Vector2(x + 0.5, y + 0.5).distance_to(middle) < middle.x * 0.96:
				within += 1
				clear += 1 if sheet.get_pixel(x, y).a < 0.5 else 0
	return float(clear) / within


## Every row of the words lies on the sheet where it is whole and within the field's
## round, and is read against the paint under it.
func _reads(sticker: DemoSticker, sheet: Image, where: String) -> void:
	var ink: Color = PAGE.sticker_ink
	var half: float = sticker.size.x / 2.0
	var to_sheet: float = sheet.get_width() / sticker.size.x
	var rows: PackedStringArray = sticker.rows()
	var boxes: Array[Rect2] = sticker.row_inks()
	for row: int in boxes.size():
		var said: String = "%s: the row %s" % [where, rows[row]]
		var ratios: Array[float] = []
		for index: int in POINTS.x * POINTS.y:
			var share: Vector2 = Vector2(index % POINTS.x, floori(float(index) / POINTS.x))
			share /= Vector2(POINTS - Vector2i.ONE)
			var lies: Vector2 = (boxes[row].position + boxes[row].size * share).rotated(
				deg_to_rad(PAGE.sticker_lean)
			)
			assert_float(lies.length()).override_failure_message(said).is_less_equal(
				PAGE.sticker_field * half
			)
			var under: Color = sheet.get_pixelv(Vector2i((lies + Vector2(half, half)) * to_sheet))
			(
				assert_float(under.a)
				. override_failure_message("%s is off the sheet at %s" % [said, lies])
				. is_equal(1.0)
			)
			ratios.append(Contrast.ratio(ink, under))
		ratios.sort()
		var most: float = ratios[floori(ratios.size() / 4.0)]
		(
			assert_float(most)
			. override_failure_message(
				"%s reaches %.2f through three quarters of it" % [said, most]
			)
			. is_greater_equal(READ.x)
		)
		var nearly: float = ratios[floori(ratios.size() / 10.0)]
		(
			assert_float(nearly)
			. override_failure_message("%s reaches %.2f through nine tenths of it" % [said, nearly])
			. is_greater_equal(READ.y)
		)


## The middle of the words' ink is the sticker's middle, across and up and down, and on
## the screen it is the middle of the box the page gives the sticker.
func _centred(sticker: DemoSticker, where: String) -> void:
	var boxes: Array[Rect2] = sticker.row_inks()
	var whole: Rect2 = boxes[0]
	for box: Rect2 in boxes:
		whole = whole.merge(box)
		assert_float(absf(box.get_center().x)).override_failure_message(where).is_less_equal(TRUE)
	assert_float(absf(whole.get_center().y)).override_failure_message(where).is_less_equal(TRUE)
	var middle: Vector2 = sticker.get_global_rect().get_center()
	(
		assert_float(sticker.on_screen(whole.get_center()).distance_to(middle))
		. override_failure_message(where)
		. is_less_equal(TRUE)
	)


## The sticker's round on the screen, its shadow counted: its middle and its radius.
func _round(title: TitleScreen) -> Vector3:
	var lies: Rect2 = title.sticker().get_global_rect()
	var fall: float = PAGE.sticker_shadow.y * title.poster().zoom()
	return Vector3(lies.get_center().x, lies.get_center().y, lies.size.x / 2.0 + fall)


func _none_touch(
	disc: Vector3, others: Dictionary[String, Rect2], least: float, where: String
) -> void:
	var middle: Vector2 = Vector2(disc.x, disc.y)
	for other: String in others:
		var box: Rect2 = others[other]
		var nearest: Vector2 = middle.clamp(box.position, box.end)
		var said: String = "%s: the sticker at %s lies on %s at %s" % [where, disc, other, box]
		(
			assert_float(nearest.distance_to(middle) - disc.z)
			. override_failure_message(said)
			. is_greater(least)
		)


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
