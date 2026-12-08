extends GdUnitTestSuite
## The prompt's slip at the bottom right (ADR 0046) on every prompt it can say, at every
## text size on both windows: as wide as its words need up to its lane (TIGHT narrower,
## they break again), so its words stand as far from its paper's painted left edge as from
## its right, and their capitals as far from its top as their last baseline from its foot;
## its paint's right edge on the board's right line and its foot where the place holds it
## whatever it says, so it grows left and up; and a prompt that fits the lane on one line
## is said on one line.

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
			var foot: float = actions.get_global_rect().end.y
			for prompt: String in prompts:
				actions.say(prompt)
				await await_idle_frame()
				var where: String = "size %d %s, %s" % [level, screen, prompt.replace("\n", " / ")]
				var slip: Rect2 = actions.slip_rect()
				var paint: Rect2 = ArtSilhouette.on_screen(reading.get_parent() as Control)
				var words: Rect2 = reading.get_global_rect()
				var font: Font = reading.get_theme_font("font")
				var px: int = reading.get_theme_font_size("font_size")
				var left: float = words.position.x - paint.position.x - edge.x
				var right: float = paint.end.x - edge.z - words.end.x
				if not _tight(reading):
					problems.append("%s: its words would fit a narrower slip" % where)
				var top: float = words.position.y + WordBox.cap_drop(font, px) - slip.position.y
				var count: int = reading.get_line_count()
				var pitch: float = font.get_height(px) + reading.get_theme_constant("line_spacing")
				var baseline: float = words.position.y + (count - 1) * pitch + font.get_ascent(px)
				var bottom: float = slip.end.y - edge.w - baseline
				if absf(left - right) > 1.0:
					problems.append("%s: %.1f left, %.1f right" % [where, left, right])
				if absf(top - edge.y - bottom) > 1.0:
					problems.append("%s: %.1f top, %.1f foot" % [where, top - edge.y, bottom])
				if absf(paint.end.x - TableDesk.right_line()) > ClipCheck.SLACK:
					problems.append("%s: its paint's right edge %.1f" % [where, paint.end.x])
				if absf(slip.end.y - foot) > ClipCheck.SLACK:
					problems.append("%s: foot %.1f, held at %.1f" % [where, slip.end.y, foot])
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
