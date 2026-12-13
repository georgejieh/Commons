class_name LedgerRules
extends RefCounted
## Draws the ledger page's ruled lines from the positions of the ledger's text, so they
## follow the text size: a hairline under every line, a margin rule, a column rule, and
## heavier rules under the totals and the title. The ink is uneven and wears with the
## corruption stage.

## Seed for the rules' unevenness, so the page is ruled the same way every time.
const SEED: int = 6011
## Length of one rule stroke before its weight and wander change, in pixels.
const STROKE: float = 12.0


## X position of the margin rule in `ledger` coordinates: `ledger_margin_gap` left of the
## leftmost text ink, measured from the first letter's bearing rather than its advance.
static func margin_x(ledger: Control) -> float:
	var leftmost: float = INF
	for child: Node in ledger.get_children():
		var label: Label = child as Label
		if child is HBoxContainer:
			label = child.get_child(0) as Label
		if label == null or not label.visible or label.text.strip_edges().is_empty():
			continue
		var font: Font = label.get_theme_font("font")
		var px: int = label.get_theme_font_size("font_size")
		var text_left: float = (label.get_global_position() - ledger.get_global_position()).x
		text_left += label.get_theme_stylebox("normal").get_margin(SIDE_LEFT)
		leftmost = minf(leftmost, text_left + WordBox.bearings(font, px, label.text.left(1)).x)
	return (leftmost if is_finite(leftmost) else 0.0) - TableDesk.DESK.ledger_margin_gap


## Baseline y of each line of `label`, top to bottom, in `root` coordinates; empty if the
## label is hidden or has no text.
static func of_label(label: Label, root: Control) -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	if not label.is_visible_in_tree() or label.text.strip_edges().is_empty():
		return result
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var pitch: float = font.get_height(px) + label.get_theme_constant("line_spacing")
	var lines: int = maxi(label.get_line_count(), 1)
	var text_top: float = (
		_top_in(label, root) + label.get_theme_stylebox("normal").get_margin(SIDE_TOP)
	)
	var spare: float = label.size.y - label.get_minimum_size().y
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			text_top += spare / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			text_top += spare
	for line: int in lines:
		result.append(text_top + line * pitch + font.get_ascent(px))
	return result


## Baseline y of each line of the `plays` list, in `root` coordinates. Paragraphs alternate
## between the head line (who played what) and the sum line; a baseline is the line top
## plus `head_ascent` or `sum_ascent`.
static func of_plays(
	plays: RichTextLabel, root: Control, head_ascent: float, sum_ascent: float
) -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	if not plays.is_visible_in_tree() or plays.get_parsed_text().is_empty():
		return result
	var text_top: float = (
		_top_in(plays, root) + plays.get_theme_stylebox("normal").get_margin(SIDE_TOP)
	)
	for line: int in plays.get_line_count():
		var first: int = plays.get_line_range(line).x
		var is_sum: bool = plays.get_character_paragraph(first) % 2 == 1
		result.append(
			text_top + plays.get_line_offset(line) + (sum_ascent if is_sum else head_ascent)
		)
	return result


## The largest ascent among `fonts` at size `px`.
static func ascent(fonts: Array[Font], px: int) -> float:
	var most: float = 0.0
	for font: Font in fonts:
		most = maxf(most, font.get_ascent(px))
	return most


## Draws a rule on `canvas` from `start_point` to `end_point` as strokes of uneven weight
## that wander and occasionally break, more so with wear. `key` seeds the unevenness, so a
## rule looks the same every time.
static func ink(
	canvas: CanvasItem,
	start_point: Vector2,
	end_point: Vector2,
	colour: Color,
	width: float,
	key: int
) -> void:
	var desk: DeskTop = TableDesk.DESK
	var wear_amount: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	var shade: Color = BowlGrime.faded(colour, wear_amount).lerp(BowlGrime.TEA, 0.35 * wear_amount)
	shade.a = colour.a * lerpf(1.0, desk.ledger_rule_fade, wear_amount)
	var break_chance: float = lerpf(
		desk.ledger_rule_breaks.x, desk.ledger_rule_breaks.y, wear_amount
	)
	var wander: float = lerpf(desk.ledger_rule_wander.x, desk.ledger_rule_wander.y, wear_amount)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + key * 7919
	var length: float = start_point.distance_to(end_point)
	var along: Vector2 = (end_point - start_point) / maxf(length, 1.0)
	var across: Vector2 = Vector2(-along.y, along.x)
	var steps: int = maxi(ceili(length / STROKE), 1)
	var previous_point: Vector2 = start_point + across * rng.randf_range(-wander, wander)
	for step: int in steps:
		var next_point: Vector2 = start_point + along * length * (step + 1) / steps
		next_point += across * rng.randf_range(-wander, wander)
		var weight: float = width * rng.randf_range(0.7, 1.15)
		var stroke: Color = Color(shade, shade.a * rng.randf_range(0.55, 1.0))
		if rng.randf() >= break_chance:
			canvas.draw_line(previous_point, next_point, stroke, weight, true)
		previous_point = next_point


## Draws the ledger's rules: a hairline under every line, heavier ones under the totals and
## title, the column rule between them, and the margin rule down the page.
static func draw(ledger: Ledger) -> void:
	var desk: DeskTop = TableDesk.DESK
	var lines: PackedFloat64Array = ledger.rule_ys()
	if lines.is_empty():
		return
	var heads: Vector2 = ledger.head_rules()
	var transfers: PackedFloat64Array = transfer_rules(ledger)
	var margin_left: float = ledger.margin_x()
	for line: int in lines.size():
		var y: float = lines[line]
		var width: float = desk.ledger_rule_width.x
		if is_equal_approx(y, heads.y) or _among(y, transfers):
			width = desk.ledger_rule_width.y
		if is_equal_approx(y, heads.x):
			width = desk.ledger_rule_width.z
		var rule_start: Vector2 = Vector2(margin_left, y)
		ink(ledger, rule_start, Vector2(ledger.size.x, y), desk.ledger_rule_ink, width, line)
	var column: float = ledger.column_x()
	var column_ink: Color = desk.ledger_rule_ink
	var thin_width: float = desk.ledger_rule_width.x
	ink(
		ledger,
		Vector2(column, heads.x),
		Vector2(column, heads.y),
		column_ink,
		thin_width,
		lines.size()
	)
	var foot: float = maxf(ledger.room, ledger.size.y)
	var margin_top: Vector2 = Vector2(margin_left, -desk.ledger_margin_gap)
	var margin_ink: Color = desk.ledger_margin_ink
	ink(ledger, margin_top, Vector2(margin_left, foot), margin_ink, thin_width, lines.size() + 1)


## Baseline y of every line on the ledger's page, top to bottom, in ledger coordinates:
## title, heads and rows, then each play line.
static func baselines(ledger: Ledger) -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	for child: Node in ledger.get_children():
		if child == ledger.plays:
			result.append_array(_plays_lines(ledger))
		elif child is Label:
			result.append_array(of_label(child as Label, ledger))
		elif child is HBoxContainer:
			result.append_array(of_label(child.get_child(0) as Label, ledger))
	return result


## Baseline y of each play line, in ledger coordinates.
static func _plays_lines(ledger: Ledger) -> PackedFloat64Array:
	var head_fonts: Array[Font] = [ScreenKit.TYPEWRITER, ScreenKit.TYPEWRITER_BOLD]
	var head_ascent: float = ascent(head_fonts, TextSize.px(Ledger.PLAY_SIZE))
	var sum_fonts: Array[Font] = [load(Ledger.SUM_FACE) as Font, load(Ledger.SCORE_FACE) as Font]
	var sum_ascent: float = maxf(head_ascent, ascent(sum_fonts, TextSize.px(Ledger.SUM_SIZE)))
	return of_plays(ledger.plays, ledger, head_ascent, sum_ascent)


## Y positions of the rules above each stakes row (a transfer): the rule under the line
## before its head, as heavy as the one under the totals. None for a transfer with no play
## above it.
static func transfer_rules(ledger: Ledger) -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	var plays: RichTextLabel = ledger.plays
	var lines: PackedFloat64Array = _plays_lines(ledger)
	var paragraphs: PackedStringArray = plays.get_parsed_text().split("\n")
	var previous_paragraph: int = -1
	for line: int in lines.size():
		var paragraph: int = plays.get_character_paragraph(plays.get_line_range(line).x)
		var starts_row: bool = paragraph != previous_paragraph and paragraph % 2 == 0 and line > 0
		if starts_row and LedgerLines.is_transfer(paragraphs[paragraph]):
			result.append(lines[line - 1] + TableDesk.DESK.ledger_rule_drop)
		previous_paragraph = paragraph
	return result


static func _among(y: float, ys: PackedFloat64Array) -> bool:
	for candidate: float in ys:
		if is_equal_approx(y, candidate):
			return true
	return false


## Y position of the rule under each baseline in `lines`: `ledger_rule_drop` below it.
static func rules_under(lines: PackedFloat64Array) -> PackedFloat64Array:
	var result: PackedFloat64Array = lines.duplicate()
	for line: int in result.size():
		result[line] += TableDesk.DESK.ledger_rule_drop
	return result


## Y positions of the two heavier rules: under the title (x) and under the last row of
## totals (y), the last row that ends in a score.
static func head_rules(ledger: Ledger) -> Vector2:
	var title: PackedFloat64Array = of_label(ledger.get_child(0) as Label, ledger)
	var last_row: PackedFloat64Array = title
	for child: Node in ledger.get_children():
		if child is HBoxContainer and (child as Control).visible:
			var lines: PackedFloat64Array = of_label(child.get_child(0) as Label, ledger)
			last_row = lines if not lines.is_empty() else last_row
	var rule_baselines: Vector2 = (
		Vector2(title[-1], last_row[-1]) if not title.is_empty() else Vector2.ZERO
	)
	return rule_baselines + Vector2.ONE * TableDesk.DESK.ledger_rule_drop


## Width of the score column for the string `widest` at size `px`: its text plus the gap to
## the column rule.
static func score_width(widest: String, px: int) -> float:
	var font: Font = ScreenKit.TYPEWRITER_BOLD
	var text_width: float = font.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return ceilf(text_width) + TableDesk.DESK.ledger_column_gap


## String key of the Commons pool's head for a row `row_width` wide with `score` beside it:
## the full name if it fits on one line in the head font, else the short name.
static func pool_head(row: HBoxContainer, score: Label, row_width: float) -> String:
	var room: float = row_width - score.get_combined_minimum_size().x
	room -= row.get_theme_constant("separation")
	var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	var full: String = TranslationServer.translate("ledger.commons").to_upper()
	var face: Font = CommonsTheme.tracked()
	var full_width: float = face.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return "ledger.commons" if full_width <= room else "ledger.commons_short"


## Aligns `score`'s baseline with the last line of `name_label`.
static func align_score(name_label: Label, score: Label) -> void:
	var lines: PackedFloat64Array = of_label(name_label, name_label)
	if lines.is_empty():
		return
	var px: int = score.get_theme_font_size("font_size")
	var top_margin: float = maxf(lines[-1] - score.get_theme_font("font").get_ascent(px), 0.0)
	var style: StyleBoxEmpty = score.get_theme_stylebox("normal")
	if absf(style.content_margin_top - top_margin) > 0.25:
		style.content_margin_top = top_margin
		score.update_minimum_size()


## Keeps `score`'s ink on the column's right edge whatever digit it ends in: the right
## margin is `ledger_score_inset` minus the last glyph's right bearing, updated on each draw.
static func hold_edge(score: Label) -> void:
	# Hold the label weakly: the deferred call may run after the table has freed it.
	var held: WeakRef = weakref(score)
	var edge: Callable = func() -> void:
		var target: Object = held.get_ref()
		if target is Label:
			_ink_edge(target as Label)
	score.draw.connect(edge.call_deferred)


static func _ink_edge(score: Label) -> void:
	if score.text.is_empty():
		return
	var px: int = score.get_theme_font_size("font_size")
	var end_bearing: float = (
		WordBox.bearings(score.get_theme_font("font"), px, score.text.right(1)).y
	)
	var right_margin: float = TableDesk.DESK.ledger_score_inset - end_bearing
	var style: StyleBox = score.get_theme_stylebox("normal")
	if absf(style.content_margin_right - right_margin) > 0.1:
		style.content_margin_right = right_margin


## Hides each ledger line that overlaps `sheet_rect` (a sheet's paper, in screen
## coordinates) and shows the rest. An empty rect shows all lines.
static func cover(ledger: Ledger, sheet_rect: Rect2) -> void:
	for node: Node in ledger.get_children():
		var line: Control = node as Control
		if line != null:
			var is_covered: bool = (
				sheet_rect.has_area() and line.get_global_rect().intersects(sheet_rect)
			)
			line.modulate.a = 0.0 if is_covered else 1.0


## Y of the top of `item` in `root` coordinates.
static func _top_in(item: Control, root: Control) -> float:
	return (root.get_global_transform().affine_inverse() * item.get_global_position()).y
