extends GdUnitTestSuite
## The scoring's four tickets keep their words off the paper's printed rule (fix 16): at
## every text size each ticket's figure and caption stand at least CLEAR px inside the
## rule on the left and the right, by ink against the rule as the paper's art paints it.
## WORK POINTS, the widest caption, stood 2 px from it. The row of tickets stands on the
## board's centre line, over the played cards it scores (fix 17: it was centred between the
## pile's left edge and the controls' column, 67 px right of the line).

## How far the words keep from the printed rule at the sides, in pixels.
const CLEAR: float = 6.0
## How far the total's flying figure stands clear above its ticket's top, by ink, in px.
const FLOAT_CLEAR: float = 4.0
## The tag a level's half Zeal floats.
const ZEAL_TAG: String = "+0.5 Zeal"

var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	Settings.set_value("reduced_motion", true)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size


## At every text size in both windows, the tickets' row, all four filled, stands on the
## board's centre line within half a pixel, inside the room the sequence gives it.
func test_the_ticket_row_stands_on_the_boards_centre_line() -> void:
	AppKit.fresh_saves(self)
	var app: App = AppKit.make(self)
	app.new_run(5)
	var problems: PackedStringArray = []
	var checked: int = 0
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			table.skip_events()
			await await_idle_frame()
			var sequence: ScoreSequence = table.moments.sequence
			var tally: ScoreTally = sequence.tally
			tally.begin(1.5)
			for index: int in 3:
				tally.figure(index, "99.9", false)
			tally.figure(ScoreTally.TOTAL, "99.9K", false)
			tally.show()
			await await_idle_frame()
			sequence.place()
			var natural: Vector2 = tally.get_combined_minimum_size()
			var row: Rect2 = tally.get_global_transform() * Rect2(Vector2.ZERO, natural)
			var where: String = "size %d %s: row %s" % [level, screen, row]
			if absf(row.get_center().x - TableDesk.centre_x()) > 0.5:
				problems.append("%s off the centre line %.1f" % [where, TableDesk.centre_x()])
			if not sequence.room().grow(0.5).encloses(row):
				problems.append("%s outside its room %s" % [where, sequence.room()])
			tally.clear()
			checked += 1
	Saves.run_service().delete()
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()
	assert_int(checked).is_equal(TextSize.count() * ClipCheck.SIZES.size())


## The first column of paper inside the panel paper's printed rule, in its art's pixels:
## past the last dark column of the double rule down the middle of its left side.
## A step with no card or Cadre of its own, as a level's Zeal, floats its tag over its
## ticket, centred on it by ink within 1 px at every text size in both windows, the tally
## scaled to its room and the ticket caught mid-stamp (fix 18: "+0.5 Zeal" stood 4 px left
## of its ticket at Standard and 8 px right at Larger).
func test_a_steps_float_centres_on_its_ticket() -> void:
	AppKit.fresh_saves(self)
	var app: App = AppKit.make(self)
	app.new_run(5)
	Settings.set_value("reduced_motion", false)
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			table.skip_events()
			await await_idle_frame()
			var moments: TableMoments = table.moments
			var where: String = "size %d %s" % [level, screen]
			var seen: Array[bool] = [false]
			var check: Callable = func(_kind: int, _at: int) -> void:
				for label: Label in moments.fx.shown_tags():
					if label.text != ZEAL_TAG:
						continue
					seen[0] = true
					var ink: Rect2 = label.get_global_transform() * TypeInk.of_label(label)
					var chit: Rect2 = moments.tally.drawn_rects()[ScoreStep.Figure.ZEAL]
					var off: float = ink.get_center().x - chit.get_center().x
					if absf(off) > 1.0:
						problems.append(
							"%s: %s stands %.1f px off its ticket" % [where, ZEAL_TAG, off]
						)
			moments.sequence.beat_began.connect(check)
			moments.on_event(_zeal_step_play())
			await TestWait.until(
				self, func() -> bool: return not moments.sequence.is_running(), "the play's score"
			)
			moments.sequence.beat_began.disconnect(check)
			if not seen[0]:
				problems.append("%s: no %s tag" % [where, ZEAL_TAG])
	Saves.run_service().delete()
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The total's figure leaves its ticket from above it, never on it (fix 19: "+567" stood on
## the WORK POINTS ticket's own 567 until it had risen): from its first frame to its last,
## the flying figure's ink stands FLOAT_CLEAR px or more above the ticket's painted top,
## and on its first it is centred on the ticket by ink within 1 px, at every text size in
## both windows.
func test_the_totals_float_starts_clear_of_its_ticket() -> void:
	AppKit.fresh_saves(self)
	var app: App = AppKit.make(self)
	app.new_run(5)
	Settings.set_value("reduced_motion", false)
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			table.skip_events()
			await await_idle_frame()
			var moments: TableMoments = table.moments
			var where: String = "size %d %s" % [level, screen]
			var first: Array[bool] = [true]
			var seen: Array[bool] = [false]
			var check: Callable = func() -> void:
				var ticket: Rect2 = moments.tally.drawn_rects()[ScoreTally.TOTAL]
				for label: Label in _fliers(moments.fx):
					seen[0] = true
					var ink: Rect2 = label.get_global_transform() * TypeInk.of_label(label)
					var clear: float = ticket.position.y - ink.end.y
					if clear < FLOAT_CLEAR - 0.01:
						problems.append(
							(
								"%s: %s stands %.1f px over its ticket's top"
								% [where, label.text, clear]
							)
						)
					var off: float = ink.get_center().x - ticket.get_center().x
					if first[0] and absf(off) > 1.0:
						problems.append(
							"%s: %s starts %.1f px off its ticket" % [where, label.text, off]
						)
					first[0] = false
			var on_landed: Callable = check.unbind(1)
			moments.tally.landed.connect(on_landed)
			moments.on_event(_zeal_step_play())
			await TestWait.until(
				self, func() -> bool: return not moments.sequence.is_running(), "the play's score"
			)
			for _frame: int in 40:
				if _fliers(moments.fx).is_empty():
					break
				check.call()
				await await_idle_frame()
			moments.tally.landed.disconnect(on_landed)
			if not seen[0]:
				problems.append("%s: the total did not fly" % where)
	Saves.run_service().delete()
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The figures in flight over the table: its shown labels that are not tags.
func _fliers(fx: TableFx) -> Array[Label]:
	var flying: Array[Label] = []
	for child: Node in fx.get_children():
		var label: Label = child as Label
		if label != null and label.visible and not fx.shown_tags().has(label):
			flying.append(label)
	return flying


## A played Bomb of fives scored by the engine with a level's half Zeal added after it.
func _zeal_step_play() -> RunEvent:
	var cards: Array[CardInstance] = RoundScript.stacked_deal(["5555"], "").hands[0].cards()
	var rules: RuleSet = RuleSet.default_rules()
	var pattern: Pattern = RoundScript.classify(cards, rules, Ranks.identity_map()).pattern
	var score: ScoreBreakdown = Scorer.score_play(
		cards, pattern, 2, 0, false, ModifierStack.new(), Scorer.DEFAULT_PARAMS, 0, null, true
	)
	var zeal: float = score.zeal
	var level: ScoreStep = ScoreStep.new(
		ScoreStep.Figure.ZEAL, ScoreStep.Source.MODIFIER, ScoreStep.Op.ADD, 0.5, zeal, zeal + 0.5
	)
	var event: RunEvent = RunEvent.new(RunEvent.Type.PLAY_SCORED, 0, 0, score.total)
	event.grain = score.grain
	event.rate = score.rate
	event.zeal = zeal + 0.5
	event.steps = score.trail
	event.steps.append(level)
	return event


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
