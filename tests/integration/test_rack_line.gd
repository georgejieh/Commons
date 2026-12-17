extends GdUnitTestSuite
## The desk's rack at every text size in both windows: items are centred on the rack's line
## with even gaps (never under rack_gap without Skip) from the calendar to Menu's keys; Menu's
## plate is inset from the shelf's right end as far as the calendar is from its left; the
## booklet's label is centred on its cover; and when space runs out the Quota's bar shrinks
## first and nothing leaves the shelf.

## Coupon count that needs three digits on the booklet.
const MANY_COUPONS: int = 999
## The narrowest any gap may be once the Quota's bar has shrunk as far as it can, in pixels.
const LEAST_GAP: float = RackRow.LEAST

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


## Each item shown on the rack and the screen box of its paint, left to right.
func _paint(hud: TableHud) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for child: Node in hud.rack().get_children():
		var item: Control = child as Control
		if item.visible:
			var painted: Rect2 = ArtSilhouette.of(item)
			painted.position += item.global_position
			found.append(painted)
	return found


## Screen y where the rack's lip starts.
func _lip() -> float:
	var desk: DeskTop = TableDesk.DESK
	return desk.rack_face.y * TableDesk.STAGE.x / desk.painting.x


## Screen box of the paint of Menu's keys at rest.
func _keys(hud: TableHud) -> Rect2:
	var menu: PropButton = hud.menu
	var keys: Rect2 = ArtSilhouette.in_rect(menu.rest_face(), menu.thing_rect())
	keys.position += menu.global_position
	return keys


## The gaps between the paint of neighbouring items from the calendar to Menu's keys, with
## the kept item's paint in the row before the keys when there is one.
func _gaps(hud: TableHud, kept: Rect2 = Rect2()) -> Array[float]:
	var paint: Array[Rect2] = _paint(hud)
	if kept.has_area():
		paint.append(kept)
	paint.append(_keys(hud))
	var found: Array[float] = []
	for index: int in range(1, paint.size()):
		found.append(paint[index].position.x - paint[index - 1].end.x)
	return found


## The gaps are even to within a pixel plus SLACK for paint fractions, and with no Skip
## none is under rack_gap.
func _check_even(gaps: Array[float], least: float, where: String) -> void:
	var message: String = "%s: gaps %s" % [where, gaps]
	assert_float(gaps.max() - gaps.min()).override_failure_message(message).is_less_equal(
		1.0 + ClipCheck.SLACK
	)
	assert_float(gaps.min()).override_failure_message(message).is_greater_equal(
		least - ClipCheck.SLACK
	)


## The paint of every item on the rack stays inside the painted shelf's face.
func _check_on_the_shelf(hud: TableHud, kept: Rect2, where: String) -> void:
	var shelf: Vector2 = RackLine.shelf_ends()
	var plate: Rect2 = hud.menu.get_global_transform() * hud.menu.plate_rect()
	var menu: Rect2 = RackLine.plate_paint(plate)
	var paint: Array[Rect2] = _paint(hud)
	paint.append_array([_keys(hud), menu])
	if kept.has_area():
		paint.append(kept)
	for painted: Rect2 in paint:
		var message: String = "%s: %s on the shelf %s" % [where, painted, shelf]
		assert_float(painted.position.x).override_failure_message(message).is_greater_equal(shelf.x)
		assert_float(painted.end.x).override_failure_message(message).is_less_equal(shelf.y)


func test_every_thing_stands_on_the_line_with_even_gaps_to_menu() -> void:
	var line: float = RackLine.rail_line()
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var where: String = "text %d at %s" % [level, screen]
			var paint: Array[Rect2] = _paint(table.hud)
			assert_int(paint.size()).is_equal(7)
			for index: int in paint.size():
				var painted: Rect2 = paint[index]
				var message: String = "%s: thing %d %s" % [where, index, painted]
				(
					assert_float(painted.get_center().y)
					. override_failure_message(message)
					. is_equal_approx(line, ClipCheck.SLACK)
				)
			_check_even(_gaps(table.hud), TableDesk.DESK.rack_gap, where)
			_check_on_the_shelf(table.hud, Rect2(), where)
			assert_float(paint[0].position.x).is_equal_approx(
				TableDesk.DESK.rack.position.x, ClipCheck.SLACK
			)


## The shelf's ends at the rack's line are where shelf_face says, at every stage of the top
## piece: the face's first lit column just inside each, its dark end just outside.
func test_the_shelfs_ends_are_where_its_paint_is() -> void:
	var face: Vector2 = TableDesk.DESK.shelf_face
	var row: int = roundi((TableDesk.DESK.rack_face.x + TableDesk.DESK.rack_face.y) / 2.0)
	for path: String in [
		"res://art/backdrops/stages/desk_top_s0.png",
		"res://art/backdrops/stages/desk_top_s4.png",
		"res://art/backdrops/desk_top.png",
	]:
		var image: Image = (load(path) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		var shade: Callable = func(from: int) -> float:
			var sum: float = 0.0
			for x: int in range(from, from + 3):
				for y: int in range(row - 2, row + 3):
					sum += image.get_pixel(x, y).get_luminance()
			return sum / 15.0
		var left_in: float = shade.call(int(face.x))
		var left_out: float = shade.call(int(face.x) - 3)
		var right_in: float = shade.call(int(face.y) - 3)
		var right_out: float = shade.call(int(face.y))
		var message: String = (
			"%s: left %.2f in, %.2f out; right %.2f in, %.2f out"
			% [path, left_in, left_out, right_in, right_out]
		)
		assert_float(left_in).override_failure_message(message).is_greater(left_out * 1.3)
		assert_float(right_in).override_failure_message(message).is_greater(right_out * 1.3)


## Menu's plate is on the rack's line, its paint inset from the shelf's right end as far as
## the calendar is inset from its left end. Its right edge is not aligned with the labels
## below (plates_right), which would put about 40 px of it past the shelf's painted end.
func test_menu_stands_on_the_shelf() -> void:
	var line: float = RackLine.rail_line()
	var shelf: Vector2 = RackLine.shelf_ends()
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var where: String = "text %d at %s" % [level, screen]
			var menu: PropButton = table.hud.menu
			var plate: Rect2 = menu.plate_rect()
			plate.position += menu.global_position
			var message: String = "%s: Menu's plate %s" % [where, plate]
			var expected: Rect2 = RackLine.menu_plate(menu.get_theme_font("font"))
			assert_vector(plate.position).override_failure_message(message).is_equal_approx(
				expected.position, Vector2.ONE * ClipCheck.SLACK
			)
			assert_vector(plate.size).override_failure_message(message).is_equal_approx(
				expected.size, Vector2.ONE * ClipCheck.SLACK
			)
			assert_float(plate.get_center().y).override_failure_message(message).is_equal_approx(
				line, ClipCheck.SLACK
			)
			var famine: Control = table.hud.famine.get_parent().get_parent() as Control
			assert_float(plate.size.y).override_failure_message(message).is_equal_approx(
				famine.size.y, ClipCheck.SLACK
			)
			var calendar: Rect2 = _paint(table.hud)[0]
			var right_in: float = shelf.y - RackLine.plate_paint(plate).end.x
			assert_float(right_in).override_failure_message(message).is_equal_approx(
				calendar.position.x - shelf.x, ClipCheck.SLACK
			)
			var keys: Rect2 = _keys(table.hud)
			assert_float(keys.end.x).override_failure_message(message).is_less_equal(
				plate.position.x
			)
			var whole: Rect2 = menu.get_global_rect().merge(keys)
			assert_float(whole.end.y).override_failure_message(message).is_less_equal(_lip())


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
			var text_width: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var side: float = (paper.size.x - text_width) / 2.0
			assert_float(side).override_failure_message("%s: %s" % [where, shown]).is_greater_equal(
				TableDesk.DESK.calendar_pad - ClipCheck.SLACK
			)


## The worst case: the largest text, longest place and three-digit coupons in both windows,
## with no Skip and with Skip's room kept before Menu's keys. With no Skip the gaps are even
## and none is under rack_gap; with Skip the Quota's bar shrinks before any gap narrows under
## rack_gap, the row ends one of its gaps before Skip, Skip stands rack_gap before the keys, and
## nothing overlaps or leaves the shelf.
func test_the_fullest_rack_keeps_even_gaps_on_the_shelf() -> void:
	_app.controller.run_loop().state.coupons = MANY_COUPONS
	for screen: Vector2i in ClipCheck.SIZES:
		var level: int = TextSize.count() - 1
		var table: TableScreen = await _table(level, screen)
		var hud: TableHud = table.hud
		var where: String = "at %s with no Skip" % screen
		_check_even(_gaps(hud), TableDesk.DESK.rack_gap, where)
		_check_on_the_shelf(hud, Rect2(), where)
		var full: float = hud.quota.custom_minimum_size.x
		var plate: Vector2 = RackLine.plate_size(hud.menu.get_theme_font("font"))
		var skip: Rect2 = hud.keep_corner(plate.x)
		for _frame: int in 4:
			await await_idle_frame()
		skip = RackLine.plate_paint(hud.keep_corner(plate.x))
		var given: float = hud.quota.custom_minimum_size.x
		where = "at %s, Skip %s, the Quota's bar %.0f" % [screen, skip, given]
		prints("RACK WORST", where, "gaps", _gaps(hud, skip))
		# A gap narrows under rack_gap only once the bar has shrunk as far as it can.
		var least: float = LEAST_GAP if given <= hud.rack().gives_least else TableDesk.DESK.rack_gap
		var gaps: Array[float] = _gaps(hud, skip)
		var to_keys: float = gaps.pop_back()
		_check_even(gaps, least, where)
		assert_float(to_keys).override_failure_message(where).is_equal_approx(
			TableDesk.DESK.rack_gap, ClipCheck.SLACK
		)
		_check_on_the_shelf(hud, skip, where)
		var others: Array[Rect2] = _paint(hud)
		others.append(_keys(hud))
		for box: Rect2 in others:
			assert_bool(box.intersects(skip)).override_failure_message(where).is_false()
		assert_float(given).override_failure_message(where).is_less(full)
		# With Skip's room given back, the bar regains the width it gave up.
		hud.keep_corner(0.0)
		for _frame: int in 4:
			await await_idle_frame()
		assert_float(hud.quota.custom_minimum_size.x).override_failure_message(where).is_equal(full)


## The rack's booklet follows the store's rule: its label is centred on the cover's face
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
## more.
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
				var message: String = "%s '%s': %.1f | %.1f" % [where, text, left, right]
				assert_float(right).override_failure_message(message).is_greater_equal(left - 1.0)
				pads.append(left)
			var spread: String = "%s: left pads %s" % [where, pads]
			assert_int(pads.size()).override_failure_message(spread).is_greater_equal(2)
			assert_float(pads.max() - pads.min()).override_failure_message(spread).is_less_equal(
				1.0
			)
