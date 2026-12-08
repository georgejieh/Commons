extends GdUnitTestSuite
## The prompt's slip at the bottom right (ADR 0046) on every prompt it can say, at every
## text size on both windows: as wide as its words need up to its lane (TIGHT narrower,
## they break again); its words' ink the pad inside its paper's paint beside their lines at
## the left, and a line said alone as far from the paint at its right, a curled corner too
## (fix 11: 17 left and 14 right), a wrapped prompt's box at least that far; their capitals
## as far from its top as their last baseline from its foot; its paint's right edge on the
## board's right line and its paint's foot on the board's foot line, prompt_foot clear of
## the glass's bevel (fix 11: 6), whatever it says, so it grows left and up; and a prompt
## that fits the lane on one line is said on one line.

const SEED: int = 4301
## How much narrower than its slip's words a label must break again: the label lets a
## line stand up to a pixel or two past its width as its glyphs round.
const TIGHT: float = 3.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	Saves.use_run_path(TestFolder.of("test_prompt_slip") + "run.json")
	Saves.run_service().delete()
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


## Whether the label is as narrow as its words: TIGHT narrower, its lines break again. A
## single word cannot break, so it holds.
func _tight(reading: Label) -> bool:
	var lines: int = reading.get_line_count()
	var width: float = reading.size.x
	reading.custom_minimum_size.x = width - TIGHT
	reading.size.x = width - TIGHT
	var tight: bool = reading.get_line_count() > lines
	reading.custom_minimum_size.x = width
	reading.size.x = width
	return tight or not reading.text.strip_edges().contains(" ")


## Every reason a play or a Campaign is refused is among the prompts the column is sized
## for, named from where the reasons are defined, each a line of the table (fix 9: they were
## listed from the compiled table, which cannot list its keys, so none was ever sized for
## and every table open printed OptimizedTranslation's warning).
func test_every_refusal_is_a_prompt() -> void:
	var prompts: Array[String] = PromptLines.every(_app.controller, false)
	var keys: Array[String] = HandModel.reason_keys()
	keys.append_array(RunTexts.campaign_reason_keys())
	for key: String in keys:
		var text: String = tr(key)
		assert_str(text).override_failure_message(key).is_not_equal(key)
		assert_bool(prompts.has(text)).override_failure_message(key).is_true()
	assert_bool(prompts.has(tr("hand.reason.does_not_beat"))).is_true()


func test_every_prompt_has_even_padding_and_grows_left_and_up() -> void:
	var prompts: Array[String] = PromptLines.every(_app.controller, false)
	prompts.append_array(PromptLines.every(_app.controller, true))
	var desk: DeskTop = TableDesk.DESK
	var edge: Vector4 = desk.prompt_edge
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			var actions: ActionBar = table.actions
			var reading: Label = actions.reading
			for prompt: String in prompts:
				actions.say(prompt)
				await await_idle_frame()
				var where: String = "size %d %s, %s" % [level, screen, prompt.replace("\n", " / ")]
				var slip: Rect2 = actions.slip_rect()
				var paint: Rect2 = ArtSilhouette.on_screen(reading.get_parent() as Control)
				var words: Rect2 = reading.get_global_rect()
				var font: Font = reading.get_theme_font("font")
				var px: int = reading.get_theme_font_size("font_size")
				var sides: Vector2 = _sides(actions, where)
				if not _tight(reading):
					problems.append("%s: its words would fit a narrower slip" % where)
				var top: float = words.position.y + WordBox.cap_drop(font, px) - slip.position.y
				var count: int = reading.get_line_count()
				var pitch: float = font.get_height(px) + reading.get_theme_constant("line_spacing")
				var baseline: float = words.position.y + (count - 1) * pitch + font.get_ascent(px)
				var bottom: float = slip.end.y - edge.w - baseline
				var gap: float = desk.prompt_gap.x
				var one_line: bool = count == 1
				if absf(sides.x - gap) > 1.0 or (one_line and absf(sides.y - gap) > 1.0):
					problems.append("%s: %.1f left, %.1f right" % [where, sides.x, sides.y])
				if not one_line and sides.y < gap - 0.5:
					problems.append(
						"%s: its box %.1f from the paint at its right" % [where, sides.y]
					)
				if absf(top - edge.y - bottom) > 1.0:
					problems.append("%s: %.1f top, %.1f foot" % [where, top - edge.y, bottom])
				if absf(paint.end.x - TableDesk.right_line()) > ClipCheck.SLACK:
					problems.append("%s: its paint's right edge %.1f" % [where, paint.end.x])
				if absf(paint.end.y - TableDesk.foot_line()) > ClipCheck.SLACK:
					problems.append("%s: its paint's foot %.1f" % [where, paint.end.y])
				if slip.size.x > desk.prompt_width + 0.5:
					problems.append("%s: %.1f wide, past its lane" % [where, slip.size.x])
				var lane: float = desk.prompt_width - (slip.size.x - words.size.x)
				var one: bool = not prompt.contains("\n")
				var across: float = (
					font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				)
				if one and across <= lane and count > 1:
					problems.append("%s: fits the lane yet takes %d lines" % [where, count])
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## From the paper's paint beside the prompt's lines, less its painted border, to its words:
## to their ink at the left (x); at the right (y), to the ink of a line said alone, or to
## the box of wrapped lines. The paint is read at its deepest from the first line's capitals
## to the last baseline, where a corner curls in.
func _sides(actions: ActionBar, where: String) -> Vector2:
	var reading: Label = actions.reading
	var slip: Control = reading.get_parent() as Control
	var paper: RoomBox = slip.get_theme_stylebox("panel") as RoomBox
	var font: Font = reading.get_theme_font("font")
	var px: int = reading.get_theme_font_size("font_size")
	var words: Rect2 = reading.get_global_rect()
	var at: Rect2 = slip.get_global_rect()
	var lines: int = reading.get_line_count()
	var pitch: float = font.get_height(px) + reading.get_theme_constant("line_spacing")
	var top: float = words.position.y - at.position.y + WordBox.cap_drop(font, px)
	var foot: float = top - WordBox.cap_drop(font, px) + (lines - 1) * pitch + font.get_ascent(px)
	var box: Rect2 = Rect2(Vector2.ZERO, at.size)
	var edge: Vector4 = TableDesk.DESK.prompt_edge
	var left_paint: float = at.position.x + paper.paint_most(box, SIDE_LEFT, top, foot) + edge.x
	var right_paint: float = at.end.x - paper.paint_most(box, SIDE_RIGHT, top, foot) - edge.z
	var said: String = reading.text.strip_edges()
	assert_bool(said.is_empty()).override_failure_message(where).is_false()
	var ink_left: float = words.position.x + WordBox.bearings(font, px, said.left(1)).x
	var ends: float = words.end.x
	if lines == 1:
		var across: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		ends = words.position.x + across - WordBox.bearings(font, px, said.right(1)).y
	return Vector2(ink_left - left_paint, right_paint - ends)


## The hint slip's sum with the type, grain, rate, zeal and total given, and percent its cut
## where one is given.
func _sum(type: String, figures: Array[String], percent: int = 0) -> String:
	var keys: Array[String] = ["grain", "rate", "zeal", "total"]
	var parts: Dictionary = {"type": type, "break": "\n"}
	for index: int in keys.size():
		parts[keys[index]] = figures[index]
	var said: String = tr("hand.sum").format(parts)
	if percent > 0:
		said += " " + tr("hand.scaled").format({"percent": percent})
	return said


## The shortest sum the game prints and the longest the prompt is sized for, at each text
## size on both windows: the total on a line of its own, the factors on one line unless
## they alone do not fit, then broken after a "×" with the longer part first; and the slip
## no wider than its longest line.
func test_a_sum_gives_its_total_a_line_of_its_own() -> void:
	var wide: String = Strings.score(PromptLines.WIDE_SCORE)
	var longest: String = _sum(
		"Four with Two Singles", [wide, wide, wide, wide], PromptLines.WIDE_PERCENT
	)
	var shortest: PackedStringArray = ["Single", "9 Grain × 1 Rate × 1 Zeal", "= 9"]
	var broken: PackedStringArray = [
		"Four with Two Singles", "1.0M Grain × 1.0M Rate ×", "1.0M Zeal", "= 1.0M (after × 150%)"
	]
	var sums: Dictionary[String, PackedStringArray] = {
		_sum("Single", ["9", "1", "1", "9"]): shortest, longest: broken
	}
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			var reading: Label = table.actions.reading
			for said: String in sums:
				table.actions.say(said)
				await await_idle_frame()
				var where: String = "size %d %s, %s" % [level, screen, said.replace("\n", " / ")]
				var shown: PackedStringArray = reading.text.replace(SumLines.NO_BREAK, " ").split(
					"\n"
				)
				if shown != sums[said] or reading.get_line_count() != shown.size():
					problems.append(
						"%s: %s in %d lines" % [where, " / ".join(shown), reading.get_line_count()]
					)
				var font: Font = reading.get_theme_font("font")
				var px: int = reading.get_theme_font_size("font_size")
				var widest: float = 0.0
				for line: String in reading.text.split("\n"):
					widest = maxf(
						widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
					)
				if reading.size.x - widest > TIGHT:
					problems.append(
						"%s: %.1f wide round a %.1f line" % [where, reading.size.x, widest]
					)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The slip's lane is measured from its paper's paint, so it is no whole number of pixels.
## A prompt whose longest word is that wide to within two pixels once halved onto its own
## floor for ever: the walk at Largest hung there on its fifth round (render 12).
func test_narrowing_ends_when_the_lane_is_a_fraction_wider_than_a_word() -> void:
	var label: Label = auto_free(Label.new())
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = "collectivisation"
	add_child(label)
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var word: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for over: float in [0.25, 0.5, 0.75, 1.25, 1.5]:
		var lane: float = ceilf(word) + over
		label.custom_minimum_size.x = lane
		label.size.x = lane
		var lines: int = label.get_line_count()
		WordBox.narrow(label)
		assert_int(label.get_line_count()).is_equal(lines)
		assert_float(label.size.x).is_less_equal(lane)
