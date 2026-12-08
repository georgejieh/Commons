extends GdUnitTestSuite
## The desk's rack (ADR 0046, the 2026-12-06 amendment), at every text size on both
## windows: every thing on it stands the middle of its paint on the rack's line, the
## middle of the rack's painted face, with one gap between the paint of neighbours; the
## calendar's place is centred on its leaf; Menu's plate is a meter plate's height on that
## line, its right edge on the controls' labels' right edge, its keys beside it to its left
## and nothing of it on the rack's lip; and when the rack runs out of room, with the
## longest place, three-digit coupons and Skip's room kept, the Quota's bar gives way first.
## The booklet's label is centred on its cover's face, as the store's is.

## Coupons enough for three digits on the booklet.
const MANY_COUPONS: int = 999

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _table(level: int, screen: Vector2i) -> TableScreen:
	Settings.set_value(TextSize.SETTING, level)
	get_tree().root.size = screen
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	for _frame: int in 4:
		await await_idle_frame()
	return table


## Each shown thing on the rack and the box of its paint on screen, left to right.
func _paint(hud: TableHud) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for child: Node in hud.rack().get_children():
		var thing: Control = child as Control
		if thing.visible:
			var seen: Rect2 = ArtSilhouette.of(thing)
			seen.position += thing.global_position
			found.append(seen)
	return found


## Where the rack's lip starts, down the screen.
func _lip() -> float:
	var desk: DeskTop = TableDesk.DESK
	return desk.rack_face.y * TableDesk.STAGE.x / desk.painting.x


func test_every_thing_stands_on_the_line_one_gap_apart() -> void:
	var line: float = RackLine.rail_line()
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var where: String = "text %d at %s" % [level, screen]
			var paint: Array[Rect2] = _paint(table.hud)
			assert_int(paint.size()).is_equal(7)
			for index: int in paint.size():
				var seen: Rect2 = paint[index]
				var said: String = "%s: thing %d %s" % [where, index, seen]
				assert_float(seen.get_center().y).override_failure_message(said).is_equal_approx(
					line, ClipCheck.SLACK
				)
				if index > 0:
					var gap: float = seen.position.x - paint[index - 1].end.x
					assert_float(gap).override_failure_message(said).is_equal_approx(
						TableDesk.DESK.rack_gap, ClipCheck.SLACK
					)
			assert_float(paint[0].position.x).is_equal_approx(
				TableDesk.DESK.rack.position.x, ClipCheck.SLACK
			)


func test_menu_stands_in_the_rack_over_the_controls() -> void:
	var line: float = RackLine.rail_line()
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var where: String = "text %d at %s" % [level, screen]
			var menu: PropButton = table.hud.menu
			var plate: Rect2 = menu.plate_rect()
			plate.position += menu.global_position
			var said: String = "%s: Menu's plate %s" % [where, plate]
			var expected: Rect2 = RackLine.menu_plate(menu.get_theme_font("font"))
			assert_vector(plate.position).override_failure_message(said).is_equal_approx(
				expected.position, Vector2.ONE * ClipCheck.SLACK
			)
			assert_vector(plate.size).override_failure_message(said).is_equal_approx(
				expected.size, Vector2.ONE * ClipCheck.SLACK
			)
			assert_float(plate.get_center().y).override_failure_message(said).is_equal_approx(
				line, ClipCheck.SLACK
			)
			var famine: Control = table.hud.famine.get_parent().get_parent() as Control
			assert_float(plate.size.y).override_failure_message(said).is_equal_approx(
				famine.size.y, ClipCheck.SLACK
			)
			# Pass's, Hint's and Rules' labels fill their places in the controls' right column.
			for below: PropButton in [
				table.actions.pass_turn, table.actions.hint, table.actions.rules
			]:
				var place: Rect2 = (below.get_parent() as Control).get_global_rect()
				(
					assert_float(plate.end.x)
					. override_failure_message("%s over %s's place %s" % [said, below.text, place])
					. is_equal_approx(place.end.x, ClipCheck.SLACK)
				)
			var keys: Rect2 = menu.thing_rect()
			keys.position += menu.global_position
			assert_float(keys.end.x).override_failure_message(said).is_less_equal(plate.position.x)
			var whole: Rect2 = menu.get_global_rect().merge(keys)
			assert_float(whole.end.y).override_failure_message(said).is_less_equal(_lip())


func test_the_calendars_place_is_centred_on_its_leaf() -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	for level: int in TextSize.count():
		var table: TableScreen = await _table(level, ClipCheck.SIZES[0])
		var status: Label = table.hud.status
		var calendar: Control = status.get_parent() as Control
		var part: RoomPart = RoomKit.part(RoomParts.CALENDAR)
		var leaf: Vector4 = TableDesk.DESK.calendar_plate - part.bleed
		var art: float = RoomKit.art(RoomParts.CALENDAR).get_height() - part.bleed.y - part.bleed.w
		leaf *= calendar.size.y / art
		var paper: Rect2 = calendar.get_global_rect().grow_individual(
			-leaf.x, -leaf.y, -leaf.z, -leaf.w
		)
		var px: int = status.get_theme_font_size("font_size")
		var drop: float = WordBox.cap_drop(font, px)
		var caps: float = status.global_position.y + drop + (font.get_ascent(px) - drop) / 2.0
		var where: String = "text %d: %s on %s" % [level, status.get_global_rect(), paper]
		assert_float(caps).override_failure_message(where).is_equal_approx(
			paper.get_center().y, ClipCheck.SLACK
		)
		var room: Rect2 = status.get_global_rect()
		assert_float(room.get_center().x).override_failure_message(where).is_equal_approx(
			paper.get_center().x, ClipCheck.SLACK
		)
		assert_int(status.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
		for shown: String in RunPlace.lines(_app.max_rounds()):
			var wide: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var side: float = (paper.size.x - wide) / 2.0
			assert_float(side).override_failure_message("%s: %s" % [where, shown]).is_greater_equal(
				TableDesk.DESK.calendar_pad - ClipCheck.SLACK
			)


## The worst the rack holds: the largest text, the longest place, three-digit coupons and
## Skip's room kept left of Menu. The Quota's bar gives up width before any gap narrows.
func test_the_quota_bar_gives_way_first_when_the_rack_is_full() -> void:
	_app.controller.run_loop().state.coupons = MANY_COUPONS
	for screen: Vector2i in ClipCheck.SIZES:
		var level: int = TextSize.count() - 1
		var table: TableScreen = await _table(level, screen)
		var hud: TableHud = table.hud
		var plate: Vector2 = RackLine.plate_size(hud.menu.get_theme_font("font"))
		var skip: Rect2 = hud.keep_corner(plate.x)
		for _frame: int in 4:
			await await_idle_frame()
		skip = hud.keep_corner(plate.x)
		var paint: Array[Rect2] = _paint(hud)
		var where: String = "at %s: the rack to %.1f, Skip %s" % [screen, paint[-1].end.x, skip]
		(
			assert_float(paint[-1].end.x + TableDesk.DESK.rack_gap)
			. override_failure_message(where)
			. is_less_equal(skip.position.x + ClipCheck.SLACK)
		)
		var given: float = hud.quota.custom_minimum_size.x
		where += ", the Quota's bar %.0f" % given
		prints("RACK WORST", where)
		# A gap narrows only once the bar has given all it can.
		if given > TableDesk.DESK.quota_least:
			assert_float(hud.rack().gap).override_failure_message(where).is_equal(
				TableDesk.DESK.rack_gap
			)
		assert_float(given).override_failure_message(where).is_less(TableDesk.DESK.quota_bar.x)
		# Skip's room given back, the bar takes back what it gave.
		hud.keep_corner(0.0)
		for _frame: int in 4:
			await await_idle_frame()
		assert_float(hud.quota.custom_minimum_size.x).override_failure_message(where).is_greater(
			given
		)


## The rack's booklet keeps the store's rule: its label in the middle of the cover's face
## with one margin all round and its count centred in it, at one, two and three digits.
func test_the_booklets_label_is_centred_on_its_face() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for coupons: int in [4, 22, MANY_COUPONS]:
				_app.controller.run_loop().state.coupons = coupons
				var table: TableScreen = await _table(level, screen)
				var booklet: CouponBooklet = (
					table.hud.rack().find_children("*", "CouponBooklet", false, false)[0]
				)
				var where: String = "text %d %s %d coupons" % [level, screen, coupons]
				BookletCheck.check(self, booklet, where)


## Each meter plate's words keep one pad from the plate's painted edge on the left, by
## their ink, and at least that on the right, where a bar wider than the words may leave
## more (fix 14: at Largest DENUNCIATION was read as 18 px in from the left and 8 from the
## right).
func test_the_meter_words_keep_one_pad_in_their_plates() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var where: String = "text %d %s" % [level, screen]
			var pads: Array[float] = []
			for child: Node in table.hud.rack().get_children():
				var plate: PanelContainer = child as PanelContainer
				var style: RoomBox = null
				if plate != null:
					style = plate.get_theme_stylebox("panel") as RoomBox
				if style == null or not plate.get_child(0) is VBoxContainer:
					continue
				var words: Label = plate.get_child(0).get_child(0)
				var font: Font = words.get_theme_font("font")
				var px: int = words.get_theme_font_size("font_size")
				var line: TextLine = TextLine.new()
				var text: String = words.text.to_upper() if words.uppercase else words.text
				line.add_string(text, font, px)
				var ink: Rect2 = TypeInk.box(line.get_rid())
				var box: StyleBox = words.get_theme_stylebox("normal")
				ink.position.x += words.global_position.x + box.content_margin_left
				var paint: Rect2 = style.painted_rect(plate.get_global_rect())
				var left: float = ink.position.x - paint.position.x
				var right: float = paint.end.x - ink.end.x
				var seen: String = "%s '%s': %.1f | %.1f" % [where, text, left, right]
				assert_float(right).override_failure_message(seen).is_greater_equal(left - 1.0)
				pads.append(left)
			var spread: String = "%s: left pads %s" % [where, pads]
			assert_int(pads.size()).override_failure_message(spread).is_greater_equal(2)
			assert_float(pads.max() - pads.min()).override_failure_message(spread).is_less_equal(
				1.0
			)
