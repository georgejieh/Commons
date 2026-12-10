extends GdUnitTestSuite
## The ledger's page rules are inked from its lines (ADR 0046), at every text size on both
## windows, with the widest score the ledger prints in every total: a rule
## ledger_rule_drop under every line's baseline, the plays' lines too; every score right
## of the column rule and ledger_score_inset inside the page's right margin, standing on
## its row's rule; no name or head starting left of the margin rule, every line on the
## page's room, and the title's rule the heaviest. The round's stakes take a name line and
## a sum line, as a play does, under a rule as heavy as the one closing the totals.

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


## The ledger at level on screen, mid-round, its totals and plays the widest it prints, or
## a round's ordinary ones, as many plays as its room holds, the round's stakes under
## them: what was seized, or rent.
func _ledger(level: int, screen: Vector2i, rent: bool = false, widest: bool = true) -> Ledger:
	Settings.set_value(TextSize.SETTING, level)
	get_tree().root.size = screen
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	var ledger: Ledger = table.ledger
	ledger.start_round(1)
	for play: int in Ledger.MAX_PLAYS:
		if widest:
			ledger.set_pending(tr("pattern.airplane_pair"))
			ledger.add_play(play % 3, 888.0, 50.0, 12.5, 99999.0)
		else:
			ledger.set_pending(tr("pattern.single"))
			ledger.add_play(play % 3, 8.0, 1.0, 1.0, 8.0)
	# The round's stakes are a row of their own, newest, at the widest (ADR 0047).
	ledger.add_stakes(rent, Ledger.WIDEST_SCORE / 2.0)
	# The landlord's total and the Commons pool both at the widest.
	for seat: int in Seats.COUNT:
		var total: float = Ledger.WIDEST_SCORE / (1.0 if seat == 1 else 2.0)
		ledger.set_final(seat, total if widest else 913.0)
	for _frame: int in 4:
		await await_idle_frame()
	return ledger


## The labels written on the page, top to bottom: the title, the heads and the names.
func _written(ledger: Ledger) -> Array[Label]:
	var made: Array[Label] = []
	for child: Node in ledger.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			made.append(child as Label)
		elif child is HBoxContainer and (child as Control).is_visible_in_tree():
			made.append(child.get_child(0) as Label)
	return made


## Where a score's figures are inked: right-aligned inside its label's right margin, from
## the ink of its first figure to the ink of its last.
func _score_box(score: Label) -> Rect2:
	var font: Font = score.get_theme_font("font")
	var px: int = score.get_theme_font_size("font_size")
	var across: float = font.get_string_size(score.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var rect: Rect2 = score.get_global_rect()
	var end: float = rect.end.x - score.get_theme_stylebox("normal").get_margin(SIDE_RIGHT)
	var start: float = end - across + WordBox.bearings(font, px, score.text.left(1)).x
	end -= WordBox.bearings(font, px, score.text.right(1)).y
	return Rect2(start, rect.position.y, end - start, rect.size.y)


## Scores ending in figures whose ink ends at different places in their advance still end
## on one edge, ledger_score_inset inside the page's right margin, within a pixel: the
## reader's 15 among 736, 234 and 219, at every text size on both windows.
func test_scores_end_on_one_edge_by_their_ink() -> void:
	var desk: DeskTop = TableDesk.DESK
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var ledger: Ledger = await _ledger(level, screen)
			for seat: int in Seats.COUNT:
				ledger.set_final(seat, [15.0, 736.0, 219.0][seat])
			for _frame: int in 3:
				await await_idle_frame()
			var right: float = ledger.get_global_position().x + ledger.size.x
			right -= desk.ledger_score_inset
			for score: Label in ledger.scores():
				var end: float = _score_box(score).end.x
				var seen: String = (
					"size %d %s: %s ends at %.2f, the edge at %.2f"
					% [level, screen, score.text, end, right]
				)
				assert_float(end).override_failure_message(seen).is_equal_approx(right, 0.5)


func test_no_head_breaks_and_the_pool_keeps_its_full_name_at_standard() -> void:
	var full: String = tr("ledger.commons").to_upper()
	var short: String = tr("ledger.commons_short").to_upper()
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var ledger: Ledger = await _ledger(level, screen)
			var where: String = "size %d %s" % [level, screen]
			var heads: PackedStringArray = []
			for label: Label in _written(ledger):
				if label.theme_type_variation != CommonsTheme.EYEBROW:
					continue
				heads.append(label.text)
				var broken: String = (
					"%s: %s takes %d lines" % [where, label.text, label.get_line_count()]
				)
				assert_int(label.get_line_count()).override_failure_message(broken).is_equal(1)
			var named: bool = heads.has(full) or heads.has(short)
			assert_bool(named).override_failure_message(where + " no pool head").is_true()
			if level == 0:
				assert_bool(heads.has(full)).override_failure_message(where + " short").is_true()
			# The short name is taken only where the full one would not hold the line.
			if heads.has(short):
				var pool: Label = ledger.scores()[0]
				var room: float = ledger.size.x - pool.get_combined_minimum_size().x
				var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
				var face: Font = CommonsTheme.tracked()
				var wide: float = face.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				assert_float(wide).override_failure_message(where + " short too soon").is_greater(
					room - 8.0
				)


## The title's rule is the heaviest on the page, the rule that closes the totals lighter and
## a hairline lightest (fix 9: the closing rule read heavier than the title's, both 3 px),
## and the title's rule stands under the title's own line.
func test_the_titles_rule_is_the_heaviest() -> void:
	var width: Vector3 = TableDesk.DESK.ledger_rule_width
	assert_float(width.z).is_greater(width.y)
	assert_float(width.y).is_greater(width.x)
	var ledger: Ledger = await _ledger(0, ClipCheck.SIZES[0])
	var heads: Vector2 = ledger.head_rules()
	assert_float(heads.x).is_equal_approx(ledger.rule_ys()[0], 0.01)
	assert_float(heads.y).is_greater(heads.x)


## The stakes take one name line and one sum line in the fullest ledger and in a round's
## ordinary one; where a play stands over them, and at Standard one does, the rule between
## is the heavier.
func test_the_stakes_take_a_name_line_and_a_sum_line_under_a_heavier_rule() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for rent: bool in [false, true]:
				for widest: bool in [true, false]:
					var ledger: Ledger = await _ledger(level, screen, rent, widest)
					var where: String = (
						"size %d %s rent %s widest %s" % [level, screen, rent, widest]
					)
					var above: bool = _check_stakes(ledger, where)
					if level == 0 and not widest:
						assert_bool(above).override_failure_message(where).is_true()


## Checks the stakes' row and its rule; says whether a play stands over it.
func _check_stakes(ledger: Ledger, where: String) -> bool:
	var plays: RichTextLabel = ledger.plays
	var paragraphs: PackedStringArray = plays.get_parsed_text().split("\n")
	var head: int = paragraphs.size() - 2
	assert_bool(LedgerLines.is_transfer(paragraphs[head])).override_failure_message(where).is_true()
	var lines: Array[int] = [0, 0]
	for line: int in plays.get_line_count():
		var paragraph: int = plays.get_character_paragraph(plays.get_line_range(line).x)
		if paragraph >= head:
			lines[paragraph - head] += 1
	assert_array(lines).override_failure_message("%s: %s" % [where, lines]).is_equal([1, 1])
	# With a play above it, the rule between them is the totals' closing weight.
	var above: bool = head > 0
	var rules: PackedFloat64Array = LedgerRules.transfer_rules(ledger)
	assert_int(rules.size()).override_failure_message(where).is_equal(1 if above else 0)
	if not above:
		return false
	var under: PackedFloat64Array = ledger.rule_ys()
	var index: int = under.find(rules[0])
	assert_int(index).override_failure_message(where).is_greater(0)
	var heads: Vector2 = ledger.head_rules()
	assert_float(rules[0]).override_failure_message(where).is_greater(heads.y)
	return true


func test_every_line_has_its_rule_under_it() -> void:
	var drop: float = TableDesk.DESK.ledger_rule_drop
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var ledger: Ledger = await _ledger(level, screen)
			var where: String = "size %d %s" % [level, screen]
			var lines: PackedFloat64Array = ledger.baselines()
			var rules: PackedFloat64Array = ledger.rule_ys()
			var written: bool = not ledger.plays.get_parsed_text().is_empty()
			var expected: int = ledger.plays.get_line_count() if written else 0
			for label: Label in _written(ledger):
				expected += label.get_line_count()
				# Each label's baselines lie inside it, between its top and its foot.
				var rect: Rect2 = label.get_rect()
				var row_top: float = (label.get_parent() as Control).position.y
				var top: float = (
					rect.position.y + (row_top if label.get_parent() != ledger else 0.0)
				)
				for line: float in LedgerRules.of_label(label, ledger):
					var seen: String = (
						"%s: %s baseline %.1f, top %.1f" % [where, label.text, line, top]
					)
					assert_float(line).override_failure_message(seen).is_between(
						top, top + rect.size.y
					)
			assert_int(lines.size()).override_failure_message(where).is_equal(expected)
			assert_int(rules.size()).is_equal(lines.size())
			for line: int in lines.size():
				var seen: String = (
					"%s: line %d at %.1f, rule %.1f" % [where, line, lines[line], rules[line]]
				)
				(
					assert_float(rules[line] - lines[line])
					. override_failure_message(seen)
					. is_equal_approx(drop, 0.01)
				)
				if line > 0:
					assert_float(lines[line]).override_failure_message(seen).is_greater(
						rules[line - 1]
					)
			# Every line stands in the page's room.
			var spill: String = "%s: last rule %.1f, room %.1f" % [where, rules[-1], ledger.room]
			assert_float(rules[-1]).override_failure_message(spill).is_less_equal(ledger.room + 0.5)


func test_scores_stand_in_their_column_and_names_right_of_the_margin() -> void:
	var desk: DeskTop = TableDesk.DESK
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var ledger: Ledger = await _ledger(level, screen)
			var where: String = "size %d %s" % [level, screen]
			var origin: Vector2 = ledger.get_global_position()
			var column: float = origin.x + ledger.column_x()
			var margin: float = origin.x + ledger.margin_x()
			var right: float = origin.x + ledger.size.x - desk.ledger_score_inset
			var rules: PackedFloat64Array = ledger.rule_ys()
			for score: Label in ledger.scores():
				if not score.is_visible_in_tree():
					continue
				var box: Rect2 = _score_box(score)
				var seen: String = (
					"%s: score %s at %s, column %.1f" % [where, score.text, box, column]
				)
				assert_float(box.position.x).override_failure_message(seen).is_greater_equal(
					column + desk.ledger_column_gap - ClipCheck.SLACK
				)
				assert_float(box.end.x).override_failure_message(seen).is_less_equal(
					right + ClipCheck.SLACK
				)
				# The score stands on its row's rule.
				var line: float = LedgerRules.of_label(score, ledger)[0] + desk.ledger_rule_drop
				var on: bool = false
				for rule: float in rules:
					on = on or absf(rule - line) <= 1.0
				assert_bool(on).override_failure_message("%s, rule %.1f" % [seen, line]).is_true()
			# The names' ink stands ledger_margin_gap right of the margin rule, the line
			# furthest left exactly so: the reader of the seventh render measured 9 to 10 px
			# from the ink when the gap was taken from the letters' advance.
			var least: float = INF
			for label: Label in _written(ledger):
				var box: Rect2 = WordBox.of(label)
				var px: int = label.get_theme_font_size("font_size")
				var font: Font = label.get_theme_font("font")
				var ink: float = box.position.x + WordBox.bearings(font, px, label.text.left(1)).x
				least = minf(least, ink)
				var seen: String = "%s: %s at %s, margin %.1f" % [where, label.text, box, margin]
				assert_float(ink - margin).override_failure_message(seen).is_greater_equal(
					desk.ledger_margin_gap - ClipCheck.SLACK
				)
				if label.get_parent() != ledger:
					assert_float(box.end.x).override_failure_message(seen).is_less_equal(
						column + ClipCheck.SLACK
					)
			var nearest: String = "%s: nearest ink %.1f, margin %.1f" % [where, least, margin]
			assert_float(least - margin).override_failure_message(nearest).is_equal_approx(
				desk.ledger_margin_gap, 0.5
			)
