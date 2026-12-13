extends GdUnitTestSuite
## Ledger rule layout at every text size and window size, with the widest scores: a rule under
## each line's baseline, scores inside the column and right margin, names right of the margin
## rule, every line within the page, the title rule heaviest, and the stakes row's two lines.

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


## Returns the table's ledger at text size `level` and window size `screen`, mid-round, filled
## with as many plays as fit and the round's stakes (seized cards, or rent). `widest` uses the
## largest scores the ledger prints; otherwise ordinary ones.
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
	# The stakes are a separate, newest row, at the widest score.
	ledger.add_stakes(rent, Ledger.WIDEST_SCORE / 2.0)
	# The landlord's total and the Commons pool both at the widest.
	for seat: int in Seats.COUNT:
		var total: float = Ledger.WIDEST_SCORE / (1.0 if seat == 1 else 2.0)
		ledger.set_final(seat, total if widest else 913.0)
	for _frame: int in 4:
		await await_idle_frame()
	return ledger


## Returns the visible labels on the page, top to bottom: the title, heads and names.
func _written(ledger: Ledger) -> Array[Label]:
	var labels: Array[Label] = []
	for child: Node in ledger.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			labels.append(child as Label)
		elif child is HBoxContainer and (child as Control).is_visible_in_tree():
			labels.append(child.get_child(0) as Label)
	return labels


## Returns the box of a score's drawn figures: right-aligned inside the label's right margin,
## from the first digit's ink to the last's.
func _score_box(score: Label) -> Rect2:
	var font: Font = score.get_theme_font("font")
	var px: int = score.get_theme_font_size("font_size")
	var text_width: float = font.get_string_size(score.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var rect: Rect2 = score.get_global_rect()
	var end: float = rect.end.x - score.get_theme_stylebox("normal").get_margin(SIDE_RIGHT)
	var start: float = end - text_width + WordBox.bearings(font, px, score.text.left(1)).x
	end -= WordBox.bearings(font, px, score.text.right(1)).y
	return Rect2(start, rect.position.y, end - start, rect.size.y)


## Scores whose last digits end at different places in their advance still end on one edge,
## `ledger_score_inset` inside the page's right margin (within 1 px), at every size.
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
				var failure: String = (
					"size %d %s: %s ends at %.2f, the edge at %.2f"
					% [level, screen, score.text, end, right]
				)
				assert_float(end).override_failure_message(failure).is_equal_approx(right, 0.5)


func test_no_head_breaks_and_the_pool_keeps_its_full_name_at_standard() -> void:
	var full: String = tr("ledger.commons").to_upper()
	var short: String = tr("ledger.commons_short").to_upper()
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var ledger: Ledger = await _ledger(level, screen)
			var context: String = "size %d %s" % [level, screen]
			var heads: PackedStringArray = []
			for label: Label in _written(ledger):
				if label.theme_type_variation != CommonsTheme.EYEBROW:
					continue
				heads.append(label.text)
				var broken: String = (
					"%s: %s takes %d lines" % [context, label.text, label.get_line_count()]
				)
				assert_int(label.get_line_count()).override_failure_message(broken).is_equal(1)
			var named: bool = heads.has(full) or heads.has(short)
			assert_bool(named).override_failure_message(context + " no pool head").is_true()
			if level == 0:
				assert_bool(heads.has(full)).override_failure_message(context + " short").is_true()
			# The short name is used only where the full one would not fit on the line.
			if heads.has(short):
				var pool: Label = ledger.scores()[0]
				var room: float = ledger.size.x - pool.get_combined_minimum_size().x
				var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
				var face: Font = CommonsTheme.tracked()
				var full_width: float = (
					face.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				)
				(
					assert_float(full_width)
					. override_failure_message(context + " short too soon")
					. is_greater(room - 8.0)
				)


## The title's rule is the heaviest on the page, the totals' closing rule lighter and a
## hairline lightest, and the title's rule sits under the title line.
func test_the_titles_rule_is_the_heaviest() -> void:
	var width: Vector3 = TableDesk.DESK.ledger_rule_width
	assert_float(width.z).is_greater(width.y)
	assert_float(width.y).is_greater(width.x)
	var ledger: Ledger = await _ledger(0, ClipCheck.SIZES[0])
	var heads: Vector2 = ledger.head_rules()
	assert_float(heads.x).is_equal_approx(ledger.rule_ys()[0], 0.01)
	assert_float(heads.y).is_greater(heads.x)


## The stakes take one name line and one sum line in the fullest and in an ordinary ledger;
## where a play sits above them (always at Standard text size), the rule between is heavier.
func test_the_stakes_take_a_name_line_and_a_sum_line_under_a_heavier_rule() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for rent: bool in [false, true]:
				for widest: bool in [true, false]:
					var ledger: Ledger = await _ledger(level, screen, rent, widest)
					var context: String = (
						"size %d %s rent %s widest %s" % [level, screen, rent, widest]
					)
					var above: bool = _check_stakes(ledger, context)
					if level == 0 and not widest:
						assert_bool(above).override_failure_message(context).is_true()


## Checks the stakes' row and its rule. Returns true if a play sits above the stakes.
func _check_stakes(ledger: Ledger, context: String) -> bool:
	var plays: RichTextLabel = ledger.plays
	var paragraphs: PackedStringArray = plays.get_parsed_text().split("\n")
	var head: int = paragraphs.size() - 2
	(
		assert_bool(LedgerLines.is_transfer(paragraphs[head]))
		. override_failure_message(context)
		. is_true()
	)
	var lines: Array[int] = [0, 0]
	for line: int in plays.get_line_count():
		var paragraph: int = plays.get_character_paragraph(plays.get_line_range(line).x)
		if paragraph >= head:
			lines[paragraph - head] += 1
	assert_array(lines).override_failure_message("%s: %s" % [context, lines]).is_equal([1, 1])
	# With a play above, the rule between them has the totals' closing weight.
	var above: bool = head > 0
	var rules: PackedFloat64Array = LedgerRules.transfer_rules(ledger)
	assert_int(rules.size()).override_failure_message(context).is_equal(1 if above else 0)
	if not above:
		return false
	var under: PackedFloat64Array = ledger.rule_ys()
	var index: int = under.find(rules[0])
	assert_int(index).override_failure_message(context).is_greater(0)
	var heads: Vector2 = ledger.head_rules()
	assert_float(rules[0]).override_failure_message(context).is_greater(heads.y)
	return true


func test_every_line_has_its_rule_under_it() -> void:
	var drop: float = TableDesk.DESK.ledger_rule_drop
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var ledger: Ledger = await _ledger(level, screen)
			var context: String = "size %d %s" % [level, screen]
			var lines: PackedFloat64Array = ledger.baselines()
			var rules: PackedFloat64Array = ledger.rule_ys()
			var written: bool = not ledger.plays.get_parsed_text().is_empty()
			var expected: int = ledger.plays.get_line_count() if written else 0
			for label: Label in _written(ledger):
				expected += label.get_line_count()
				# Each baseline lies between the label's top and bottom.
				var rect: Rect2 = label.get_rect()
				var row_top: float = (label.get_parent() as Control).position.y
				var top: float = (
					rect.position.y + (row_top if label.get_parent() != ledger else 0.0)
				)
				for line: float in LedgerRules.of_label(label, ledger):
					var failure: String = (
						"%s: %s baseline %.1f, top %.1f" % [context, label.text, line, top]
					)
					assert_float(line).override_failure_message(failure).is_between(
						top, top + rect.size.y
					)
			assert_int(lines.size()).override_failure_message(context).is_equal(expected)
			assert_int(rules.size()).is_equal(lines.size())
			for line: int in lines.size():
				var failure: String = (
					"%s: line %d at %.1f, rule %.1f" % [context, line, lines[line], rules[line]]
				)
				(
					assert_float(rules[line] - lines[line])
					. override_failure_message(failure)
					. is_equal_approx(drop, 0.01)
				)
				if line > 0:
					assert_float(lines[line]).override_failure_message(failure).is_greater(
						rules[line - 1]
					)
			# Every line fits in the page.
			var spill: String = "%s: last rule %.1f, room %.1f" % [context, rules[-1], ledger.room]
			assert_float(rules[-1]).override_failure_message(spill).is_less_equal(ledger.room + 0.5)


func test_scores_stand_in_their_column_and_names_right_of_the_margin() -> void:
	var desk: DeskTop = TableDesk.DESK
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var ledger: Ledger = await _ledger(level, screen)
			var context: String = "size %d %s" % [level, screen]
			var origin: Vector2 = ledger.get_global_position()
			var column: float = origin.x + ledger.column_x()
			var margin: float = origin.x + ledger.margin_x()
			var right: float = origin.x + ledger.size.x - desk.ledger_score_inset
			var rules: PackedFloat64Array = ledger.rule_ys()
			for score: Label in ledger.scores():
				if not score.is_visible_in_tree():
					continue
				var box: Rect2 = _score_box(score)
				var failure: String = (
					"%s: score %s at %s, column %.1f" % [context, score.text, box, column]
				)
				assert_float(box.position.x).override_failure_message(failure).is_greater_equal(
					column + desk.ledger_column_gap - ClipCheck.SLACK
				)
				assert_float(box.end.x).override_failure_message(failure).is_less_equal(
					right + ClipCheck.SLACK
				)
				# The score sits on its row's rule.
				var line: float = LedgerRules.of_label(score, ledger)[0] + desk.ledger_rule_drop
				var is_on_rule: bool = false
				for rule: float in rules:
					is_on_rule = is_on_rule or absf(rule - line) <= 1.0
				(
					assert_bool(is_on_rule)
					. override_failure_message("%s, rule %.1f" % [failure, line])
					. is_true()
				)
			# Measured from the ink, not the glyph advance, the leftmost name is exactly
			# `ledger_margin_gap` right of the margin rule.
			var least: float = INF
			for label: Label in _written(ledger):
				var box: Rect2 = WordBox.of(label)
				var px: int = label.get_theme_font_size("font_size")
				var font: Font = label.get_theme_font("font")
				var ink: float = box.position.x + WordBox.bearings(font, px, label.text.left(1)).x
				least = minf(least, ink)
				var failure: String = (
					"%s: %s at %s, margin %.1f" % [context, label.text, box, margin]
				)
				assert_float(ink - margin).override_failure_message(failure).is_greater_equal(
					desk.ledger_margin_gap - ClipCheck.SLACK
				)
				if label.get_parent() != ledger:
					assert_float(box.end.x).override_failure_message(failure).is_less_equal(
						column + ClipCheck.SLACK
					)
			var nearest: String = "%s: nearest ink %.1f, margin %.1f" % [context, least, margin]
			assert_float(least - margin).override_failure_message(nearest).is_equal_approx(
				desk.ledger_margin_gap, 0.5
			)
