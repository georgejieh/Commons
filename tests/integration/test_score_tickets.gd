extends GdUnitTestSuite
## The scoring's four tickets keep their words off the paper's printed rule (fix 16): at
## every text size each ticket's figure and caption stand at least CLEAR px inside the
## rule on the left and the right, by ink against the rule as the paper's art paints it.
## WORK POINTS, the widest caption, stood 2 px from it.

## How far the words keep from the printed rule at the sides, in pixels.
const CLEAR: float = 6.0

var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	Settings.set_value("reduced_motion", true)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size


## The first column of paper inside the panel paper's printed rule, in its art's pixels:
## past the last dark column of the double rule down the middle of its left side.
func _rule_end() -> int:
	var image: Image = ScreenKit.ART.panel_paper.get_image()
	if image.is_compressed():
		image.decompress()
	var row: int = int(image.get_height() / 2.0)
	var last: int = 0
	for x: int in int(CommonsTheme.SHEET_BORDER):
		if image.get_pixel(x, row).get_luminance() < 0.5:
			last = x
	return last + 1


func test_each_tickets_words_keep_off_its_printed_rule() -> void:
	var rule: float = float(_rule_end())
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var tally: ScoreTally = auto_free(ScoreTally.new())
		get_tree().root.add_child(tally)
		tally.begin(1.5)
		for index: int in 3:
			tally.figure(index, "99.9", false)
		tally.figure(ScoreTally.TOTAL, "99.9K", false)
		await await_idle_frame()
		await await_idle_frame()
		for tile: PanelContainer in tally.find_children("*", "PanelContainer", false, false):
			var paper: Rect2 = tile.get_global_rect()
			for label: Label in tile.find_children("*", "Label", true, false):
				var ink: Rect2 = _ink(label)
				var left: float = ink.position.x - (paper.position.x + rule)
				var right: float = (paper.end.x - rule) - ink.end.x
				if minf(left, right) < CLEAR - 0.5:
					problems.append(
						"size %d '%s': %.1f | %.1f from the rule" % [level, label.text, left, right]
					)
		tally.queue_free()
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The box a centred label's ink fills on screen, across.
func _ink(label: Label) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var line: TextLine = TextLine.new()
	line.add_string(label.text, font, px)
	var box: Rect2 = TypeInk.box(line.get_rid())
	var start: float = (label.size.x - line.get_size().x) / 2.0
	box.position += label.global_position + Vector2(start, font.get_ascent(px))
	return box
