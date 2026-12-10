extends GdUnitTestSuite
## The rack's gauges keep their bars off their plates' brass (fix 15): at every text size
## on both windows, with the bars empty, part full and full, each bar keeps one pad from the
## plate's painted inner rule on its left, its right and its foot, by paint, and the
## gauge's name keeps that pad from the top by its ink. The pad is 12 px, so no letter of
## the name and no pixel of the bar comes within 3 px of a rivet's paint (fix 16); the
## name's ink and the bar share a left edge, and the bar is at least bar_least tall.

## How near two pads must be to count as one, in pixels.
const SAME: float = 1.0
## The bars' fills shown: empty, part full and full, as shares.
const FILLS: Array[float] = [0.0, 0.5, 1.0]
## How far every letter and the bar keep from a rivet's paint, in pixels.
const RIVET_CLEAR: float = 3.0
## A plate's rivets, in from its sprite's sides at each corner on both axes in the sprite's
## own pixels: where their paint starts and where it ends.
const RIVET: Vector2 = Vector2(10.0, 21.0)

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


## The plate's face starts right inside its rim's inner rule on every side: of the three
## lines just outside the face, the one next to it is the darkest, along the middle half
## of each side (fix 17: the foot's face was read three lines up, at the rule's bevel, so
## the foot's pad by paint was 2 to 3 px more than the sides').
func test_the_plates_face_starts_at_its_rules_darkest_line() -> void:
	var image: Image = RoomKit.art(RoomParts.LABEL).get_image()
	if image.is_compressed():
		image.decompress()
	var face: Vector4 = TableDesk.DESK.plate_face
	var extent: Vector2i = image.get_size()
	for side: int in 4:
		var across: bool = side == SIDE_LEFT or side == SIDE_RIGHT
		var length: int = extent.y if across else extent.x
		var depth: int = int(face[side])
		var shades: Array[float] = []
		for out: int in 3:
			var line: int = depth - 1 - out
			var sum: float = 0.0
			for along: int in range(floori(length / 4.0), floori(length * 0.75)):
				var at: Vector2i = _at_depth(extent, side, line, along)
				sum += image.get_pixelv(at).get_luminance()
			shades.append(sum)
		(
			assert_float(shades[0])
			. override_failure_message("side %d: lines out %s" % [side, shades])
			. is_less(minf(shades[1], shades[2]))
		)


func _at_depth(extent: Vector2i, side: int, line: int, along: int) -> Vector2i:
	match side:
		SIDE_LEFT:
			return Vector2i(line, along)
		SIDE_TOP:
			return Vector2i(along, line)
		SIDE_RIGHT:
			return Vector2i(extent.x - 1 - line, along)
	return Vector2i(along, extent.y - 1 - line)


## The plate's face the pads are read from is where its art paints the rim's inner rule:
## darker just outside it than just inside, down the middle of each side.
func test_the_plates_face_is_where_its_rule_is_painted() -> void:
	var image: Image = RoomKit.art(RoomParts.LABEL).get_image()
	if image.is_compressed():
		image.decompress()
	var face: Vector4 = TableDesk.DESK.plate_face
	var last: Vector2i = image.get_size() - Vector2i.ONE
	var middle: Vector2i = Vector2i(Vector2(last) * 0.5)
	var sides: Array[Array] = [
		[Vector2i(int(face.x) - 1, middle.y), Vector2i(int(face.x) + 2, middle.y)],
		[Vector2i(middle.x, int(face.y) - 1), Vector2i(middle.x, int(face.y) + 2)],
		[
			Vector2i(last.x - int(face.z) + 1, middle.y),
			Vector2i(last.x - int(face.z) - 2, middle.y)
		],
		[
			Vector2i(middle.x, last.y - int(face.w) + 1),
			Vector2i(middle.x, last.y - int(face.w) - 2)
		],
	]
	for side: Array in sides:
		var rule: float = image.get_pixelv(side[0]).get_luminance()
		var paper: float = image.get_pixelv(side[1]).get_luminance()
		assert_float(rule).override_failure_message("%s: %.2f, %.2f" % [side, rule, paper]).is_less(
			paper - 0.15
		)


func test_each_bar_keeps_one_pad_from_its_plates_rim() -> void:
	var pad: float = TableDesk.DESK.plate_pad
	var face: Vector4 = RackGauge.face_inset()
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var hud: TableHud = table.hud
			for fill: float in FILLS:
				hud.famine.value = fill * hud.famine.max_value
				hud.denunciation.value = fill * hud.denunciation.max_value
				hud.quota.set_target(100.0)
				hud.quota.show_value(fill * 100.0)
				await await_idle_frame()
				var plates: int = 0
				for child: Node in hud.rack().get_children():
					var plate: PanelContainer = child as PanelContainer
					if plate == null or not plate.get_child(0) is VBoxContainer:
						continue
					plates += 1
					var lines: VBoxContainer = plate.get_child(0)
					var inner: Rect2 = plate.get_global_rect().grow_individual(
						-face.x, -face.y, -face.z, -face.w
					)
					var where: String = (
						"text %d %s fill %.1f plate %d" % [level, screen, fill, plates]
					)
					var label: Label = lines.get_child(0)
					var top: float = (
						label.global_position.y + RackGauge.ink_top(label) - inner.position.y
					)
					var bar: Rect2 = (lines.get_child(1) as Control).get_global_rect()
					var ink: float = label.global_position.x + RackGauge.ink_left(label)
					if absf(ink - bar.position.x) > 0.5:
						problems.append(
							"%s: ink left %.2f, bar %.2f" % [where, ink, bar.position.x]
						)
					var pads: Array[float] = [
						bar.position.x - inner.position.x,
						inner.end.x - bar.end.x,
						inner.end.y - bar.end.y,
						top,
					]
					if pads.max() - pads.min() > SAME or absf(pads.min() - pad) > SAME:
						problems.append("%s: pads left, right, foot, top %s" % [where, pads])
				if plates != 3:
					problems.append("text %d %s: %d gauges" % [level, screen, plates])
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The plate's rivets are where RIVET says its art paints them: each corner's box
## holds the rivet's dark ring, and the paper just inside it, toward the plate's middle,
## holds none of it.
func test_the_plates_rivets_are_where_their_paint_is() -> void:
	var image: Image = RoomKit.art(RoomParts.LABEL).get_image()
	if image.is_compressed():
		image.decompress()
	var span: Vector2 = RIVET
	var wide: int = image.get_width()
	var tall: int = image.get_height()
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var darkest: float = 1.0
		var beside: float = 1.0
		for along: int in range(int(span.x), int(span.y)):
			for across: int in range(int(span.x), int(span.y)):
				darkest = minf(darkest, _lum(image, corner, along, across, wide, tall))
			for over: int in [int(span.y) + 1, int(span.y) + 2]:
				beside = minf(beside, _lum(image, corner, along, over, wide, tall))
				beside = minf(beside, _lum(image, corner, over, along, wide, tall))
		var seen: String = "%s: ring %.2f, beside %.2f" % [corner, darkest, beside]
		assert_float(darkest).override_failure_message(seen).is_less(0.25)
		assert_float(beside).override_failure_message(seen).is_greater(0.25)


## The luminance at x, y in from corner's sides of an image wide by tall.
func _lum(image: Image, corner: Vector2i, x: int, y: int, wide: int, tall: int) -> float:
	var at: Vector2i = Vector2i(
		wide - 1 - x if corner.x == 1 else x, tall - 1 - y if corner.y == 1 else y
	)
	return image.get_pixelv(at).get_luminance()


func test_no_letter_or_bar_comes_near_a_rivet() -> void:
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var hud: TableHud = table.hud
			for fill: float in FILLS:
				hud.famine.value = fill * hud.famine.max_value
				hud.denunciation.value = fill * hud.denunciation.max_value
				hud.quota.set_target(100.0)
				hud.quota.show_value(fill * 100.0)
				await await_idle_frame()
				for plate: PanelContainer in _plates(hud):
					var where: String = "text %d %s fill %.1f" % [level, screen, fill]
					_check_rivets(plate, where, problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _plates(hud: TableHud) -> Array[PanelContainer]:
	var found: Array[PanelContainer] = []
	for child: Node in hud.rack().get_children():
		var plate: PanelContainer = child as PanelContainer
		if plate != null and plate.get_child(0) is VBoxContainer:
			found.append(plate)
	return found


func _check_rivets(plate: PanelContainer, where: String, problems: PackedStringArray) -> void:
	var lines: VBoxContainer = plate.get_child(0)
	var label: Label = lines.get_child(0)
	var ink: Rect2 = _ink(label)
	var bar: Rect2 = (lines.get_child(1) as Control).get_global_rect()
	var named: String = "%s '%s' ink %s bar %s" % [where, label.text, ink, bar]
	for rivet: Rect2 in _rivets(plate.get_global_rect()):
		var near: Rect2 = rivet.grow(RIVET_CLEAR)
		if near.intersects(ink) or near.intersects(bar):
			problems.append("%s: within %.0f px of the rivet %s" % [named, RIVET_CLEAR, rivet])
	# The ink's left edge by paint (RackGauge.ink_left): the glyph's box is padded.
	var left: float = label.global_position.x + RackGauge.ink_left(label)
	if absf(left - bar.position.x) > SAME:
		problems.append(named + ": the name and the bar do not share a left edge")
	if bar.size.y < TableDesk.DESK.bar_least - 0.01:
		problems.append(named + ": the bar is under %.0f px" % TableDesk.DESK.bar_least)


## The box a label's ink fills on screen.
func _ink(label: Label) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var line: TextLine = TextLine.new()
	line.add_string(label.text.to_upper() if label.uppercase else label.text, font, px)
	var box: Rect2 = TypeInk.box(line.get_rid())
	box.position += label.global_position + Vector2(0.0, font.get_ascent(px))
	return box


## The four rivets' paint on a plate drawn in box, on screen.
func _rivets(box: Rect2) -> Array[Rect2]:
	var part: RoomPart = RoomKit.part(RoomParts.LABEL)
	var span: Vector2 = (RIVET - Vector2.ONE * part.bleed.x) * part.drawn
	var made: Array[Rect2] = []
	for right: bool in [false, true]:
		for low: bool in [false, true]:
			var x: float = box.end.x - span.y if right else box.position.x + span.x
			var y: float = box.end.y - span.y if low else box.position.y + span.x
			made.append(Rect2(x, y, span.y - span.x, span.y - span.x))
	return made
