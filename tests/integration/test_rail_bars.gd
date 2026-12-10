extends GdUnitTestSuite
## The rack's gauges keep their bars off their plates' brass (fix 15): at every text size
## on both windows, with the bars empty, part full and full, each bar keeps one pad from the
## plate's painted inner rule on its left, its right and its foot, by paint, and the
## gauge's name keeps that pad from the top by its ink.

## How near two pads must be to count as one, in pixels.
const SAME: float = 1.0
## The bars' fills shown: empty, part full and full, as shares.
const FILLS: Array[float] = [0.0, 0.5, 1.0]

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
