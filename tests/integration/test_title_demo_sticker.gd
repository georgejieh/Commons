extends GdUnitTestSuite
## The demo's sticker on the title: a round painted sheet with type, stuck over the poster's
## sun. Only the demo title has it; it is not a control. Its words stay inside the flat field,
## centred, and readable at every stage. It covers only the sun at every text size and window
## size, and is torn from the stage where the sun becomes an eye so the eye shows through.

const PAGE: TitlePage = TitlePoster.PAGE
const KEPT: String = "user://crashes/2000-01-01T00.00.00"
## Stages the sticker's sheet is painted for.
const STAGES: Array[int] = [0, 4, 7, 9]
## The sun's disc in painting coordinates: its centre (x, y) and radius (z).
const SUN: Vector3 = Vector3(1350.0, 178.0, 118.0)
## The light in the eye's iris at the stages where the sun is an eye, in painting coordinates.
const IRIS: Vector2 = Vector2(1428.0, 109.0)
## The banner pole's right end in painting coordinates: its knob and the knot under it, and
## the tassels hanging from the knot.
const POLE: Array[Rect2] = [Rect2(1150.0, 128.0, 44.0, 72.0), Rect2(1130.0, 200.0, 86.0, 220.0)]
## Minimum clearance in pixels between the sticker with its shadow and everything else on the
## page (x), and the notice sheet hanging below the sun (y).
const CLEAR: Vector2 = Vector2(4.0, 1.0)
## Largest allowed distance, in pixels, from the centre of the words' ink to the sticker's centre.
const TRUE: float = 1.0
## Minimum contrast of the words against the paint under them, over three quarters (x) and
## nine tenths (y) of each row's ground; the rest is scuffs as pale as the ink.
const READ: Vector2 = Vector2(4.5, 3.0)
## Number of sample points per row of ink, across and down.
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


## The sticker is a sheet with type: the title strings sized from the text size and never
## below Standard, broken at the same words at every size and window, and tilted a few
## degrees. It is not a control, so focus and pointer pass it.
func test_the_sticker_is_type_on_a_sheet_and_not_a_control() -> void:
	var broken: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var context: String = "text size %d at %s" % [level, screen_size]
			var title: TitleScreen = await _show(true)
			var sticker: DemoSticker = title.sticker()
			var words: PackedStringArray = [tr("title.demo.heading"), tr("title.demo.line")]
			assert_array(sticker.words()).is_equal(words)
			assert_str(words[0]).is_not_equal("title.demo.heading")
			assert_str(words[1]).is_not_equal("title.demo.line")
			assert_str(sticker.accessibility_name).is_equal(" ".join(words))
			var px: Vector2i = sticker.words_px()
			for size_index: int in 2:
				var base: int = PAGE.sticker_sizes[size_index]
				assert_int(px[size_index]).override_failure_message(context).is_between(
					base, TextSize.px(base)
				)
			# The heading is larger, and at Standard both sizes are unscaled.
			assert_int(px.x).override_failure_message(context).is_greater(px.y)
			if level == 0:
				assert_vector(px).override_failure_message(context).is_equal(PAGE.sticker_sizes)
			var rows: PackedStringArray = sticker.rows()
			assert_str(" ".join(rows)).is_equal(" ".join(words))
			assert_int(rows.size()).override_failure_message(context).is_equal(4)
			broken = rows if broken.is_empty() else broken
			assert_array(rows).override_failure_message(context).is_equal(broken)
			assert_int(sticker.focus_mode).is_equal(Control.FOCUS_NONE)
			assert_int(sticker.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
			assert_float(absf(PAGE.sticker_lean)).is_between(2.0, 8.0)
			assert_bool(title.cloth().has_focus()).is_true()
	# The line grows with the text size where the field has room.
	Settings.set_value(TextSize.SETTING, TextSize.count() - 1)
	get_tree().root.size = ClipCheck.SIZES[0]
	var largest: TitleScreen = await _show(true)
	assert_int(largest.sticker().words_px().y).is_greater(PAGE.sticker_sizes.y)


## At every stage, text size and window size every row of words lies on the sticker's flat
## field, within its border and readable against the paint, with the ink centred on the sticker.
func test_the_words_sit_true_on_the_flat_field_at_every_stage() -> void:
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		var sheet: Image = RoomKit.art(RoomParts.STICKER).get_image()
		for level: int in TextSize.count():
			Settings.set_value(TextSize.SETTING, level)
			for screen_size: Vector2i in ClipCheck.SIZES:
				get_tree().root.size = screen_size
				var context: String = "stage %d, text size %d at %s" % [stage, level, screen_size]
				var title: TitleScreen = await _show(true)
				_reads(title.sticker(), sheet, context)
				_centred(title.sticker(), context)


## At every text size and window size, with the family's file on the post, the sticker is
## fully on screen over the sun's disc, covers it, and touches nothing else: not the name,
## banner pole or tassels, cloth, boards, the file's card or a face.
func test_the_sticker_covers_the_sun_and_nothing_else() -> void:
	_file_an_entry()
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var context: String = "text size %d at %s" % [level, screen_size]
			var title: TitleScreen = await _show(true)
			var poster: TitlePoster = title.poster()
			var disc: Vector3 = _round(title)
			var screen: Rect2 = get_tree().root.get_visible_rect()
			(
				assert_bool(screen.encloses(title.sticker().get_global_rect()))
				. override_failure_message(context)
				. is_true()
			)
			var sun: Vector2 = poster.on_screen(Vector2(SUN.x, SUN.y))
			var covered: float = sun.distance_to(Vector2(disc.x, disc.y)) + SUN.z * poster.zoom()
			assert_float(covered).override_failure_message(context).is_less_equal(disc.z)
			var others: Dictionary[String, Rect2] = {
				"the name": title.word().get_global_rect(),
				"the cloth": title.cloth().get_global_rect(),
				"the banner's pole": poster.box_on_screen(POLE[0]),
				"the banner's tassels": poster.box_on_screen(POLE[1]),
			}
			assert_object(title.stamp()).override_failure_message(context).is_not_null()
			for corner: Vector2 in title.stamp().corners_on_screen():
				others["the file's card at %s" % corner] = Rect2(corner, Vector2.ZERO)
			for board: SignBoard in title.boards():
				others["the board %s" % board.text] = board.get_global_rect()
			for index: int in PAGE.faces.size():
				others["face %d" % index] = poster.box_on_screen(PAGE.faces[index])
			_none_touch(disc, others, CLEAR.x, context)


## A notice hung on the post does not reach the sticker, neither its sheet nor its choice
## boards.
func test_a_notice_does_not_reach_the_sticker() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var context: String = "text size %d at %s" % [level, screen_size]
			_app.kept_crash = KEPT
			var title: TitleScreen = await _show(true)
			var notice: SessionNotice = null
			for child: Node in title.get_children():
				notice = child as SessionNotice if child is SessionNotice else notice
			assert_object(notice).override_failure_message(context).is_not_null()
			var others: Dictionary[String, Rect2] = {"the notice": notice.sheet().get_global_rect()}
			for choice: Button in notice.buttons():
				others["the choice %s" % choice.text] = choice.get_global_rect()
			_none_touch(_round(title), others, CLEAR.y, context)
			notice.free()


## The sheet is whole over the sun while the sun is a sun and, from the stage the sun is an
## eye, torn away over the iris so the eye shows through. Each painted stage has its own sheet.
func test_the_sheet_wears_and_is_torn_where_the_eye_looks_out() -> void:
	var from: Vector2 = (IRIS - PAGE.sticker_box.position) / PAGE.sticker_box.size
	var sheets: Array[Image] = []
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		var sheet: Image = RoomKit.art(RoomParts.STICKER).get_image()
		var iris: Vector2i = Vector2i(from * Vector2(sheet.get_size()))
		var message: String = "stage %d" % stage
		var shown: float = _clear_share(sheet)
		if stage < BowlGrime.EYE_STAGE:
			assert_float(sheet.get_pixelv(iris).a).override_failure_message(message).is_equal(1.0)
			assert_float(shown).override_failure_message(message).is_less(0.01)
		else:
			assert_float(sheet.get_pixelv(iris).a).override_failure_message(message).is_equal(0.0)
			assert_float(shown).override_failure_message(message).is_between(0.05, 0.3)
		sheets.append(sheet)
	assert_bool(sheets[0].get_data() == sheets[1].get_data()).is_false()
	assert_bool(sheets[1].get_data() == sheets[2].get_data()).is_false()
	# A hard shadow falls down and to the right.
	assert_float(PAGE.sticker_shadow.x).is_between(1.0, 6.0)
	assert_float(PAGE.sticker_shadow.y).is_between(1.0, 6.0)
	assert_float(PAGE.sticker_shadow.z).is_between(0.3, 0.7)


## Share of the sticker's circular area that a sheet leaves transparent.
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


## Every row of words lies on opaque sheet within the field's circle and is readable against
## the paint under it.
func _reads(sticker: DemoSticker, sheet: Image, context: String) -> void:
	var ink: Color = PAGE.sticker_ink
	var half: float = sticker.size.x / 2.0
	var to_sheet: float = sheet.get_width() / sticker.size.x
	var rows: PackedStringArray = sticker.rows()
	var boxes: Array[Rect2] = sticker.row_inks()
	for row: int in boxes.size():
		var message: String = "%s: the row %s" % [context, rows[row]]
		var ratios: Array[float] = []
		for index: int in POINTS.x * POINTS.y:
			var share: Vector2 = Vector2(index % POINTS.x, floori(float(index) / POINTS.x))
			share /= Vector2(POINTS - Vector2i.ONE)
			var ink_point: Vector2 = (boxes[row].position + boxes[row].size * share).rotated(
				deg_to_rad(PAGE.sticker_lean)
			)
			assert_float(ink_point.length()).override_failure_message(message).is_less_equal(
				PAGE.sticker_field * half
			)
			var under: Color = sheet.get_pixelv(
				Vector2i((ink_point + Vector2(half, half)) * to_sheet)
			)
			(
				assert_float(under.a)
				. override_failure_message("%s is off the sheet at %s" % [message, ink_point])
				. is_equal(1.0)
			)
			ratios.append(Contrast.ratio(ink, under))
		ratios.sort()
		var most: float = ratios[floori(ratios.size() / 4.0)]
		(
			assert_float(most)
			. override_failure_message(
				"%s reaches %.2f through three quarters of it" % [message, most]
			)
			. is_greater_equal(READ.x)
		)
		var nearly: float = ratios[floori(ratios.size() / 10.0)]
		(
			assert_float(nearly)
			. override_failure_message(
				"%s reaches %.2f through nine tenths of it" % [message, nearly]
			)
			. is_greater_equal(READ.y)
		)


## The centre of the words' ink is the sticker's centre, horizontally and vertically, and on
## screen it is the centre of the box the page gives the sticker.
func _centred(sticker: DemoSticker, context: String) -> void:
	var boxes: Array[Rect2] = sticker.row_inks()
	var whole: Rect2 = boxes[0]
	for box: Rect2 in boxes:
		whole = whole.merge(box)
		assert_float(absf(box.get_center().x)).override_failure_message(context).is_less_equal(TRUE)
	assert_float(absf(whole.get_center().y)).override_failure_message(context).is_less_equal(TRUE)
	var middle: Vector2 = sticker.get_global_rect().get_center()
	(
		assert_float(sticker.on_screen(whole.get_center()).distance_to(middle))
		. override_failure_message(context)
		. is_less_equal(TRUE)
	)


## The sticker's circle on screen, including its shadow: centre (x, y) and radius (z).
func _round(title: TitleScreen) -> Vector3:
	var sticker_rect: Rect2 = title.sticker().get_global_rect()
	var fall: float = PAGE.sticker_shadow.y * title.poster().zoom()
	return Vector3(
		sticker_rect.get_center().x, sticker_rect.get_center().y, sticker_rect.size.x / 2.0 + fall
	)


func _none_touch(
	disc: Vector3, others: Dictionary[String, Rect2], least: float, context: String
) -> void:
	var middle: Vector2 = Vector2(disc.x, disc.y)
	for other: String in others:
		var box: Rect2 = others[other]
		var nearest: Vector2 = middle.clamp(box.position, box.end)
		var message: String = "%s: the sticker at %s lies on %s at %s" % [context, disc, other, box]
		(
			assert_float(nearest.distance_to(middle) - disc.z)
			. override_failure_message(message)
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
