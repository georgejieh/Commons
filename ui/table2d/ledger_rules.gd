class_name LedgerRules
extends RefCounted
## The ledger page's rules, inked from the ledger's own lines so they follow the text size
## (ADR 0046): a hairline a little under every line's baseline, a margin rule left of the
## names, a column rule left of the scores, a heavier rule under the totals and the
## heaviest under the title. The painted page carries no rules of its own. Nothing is
## clean: the ink is faint and uneven, with breaks and a little wander, and wears with the
## stage like the page; it never out-shouts the words.

## The seed the rules' unevenness is drawn from, so the same page is ruled every time.
const SEED: int = 6011
## How long one stroke of a rule is before its weight and wander change, in pixels.
const STROKE: float = 12.0


## Where a ledger's margin rule stands, in its own coordinates: ledger_margin_gap left of
## the ink of the line written furthest left, its first letter's bearing counted, not its
## advance, so the gap is the one the eye reads (fix 8: 9 to 10 px against 8).
static func margin_x(ledger: Control) -> float:
	var least: float = INF
	for child: Node in ledger.get_children():
		var label: Label = child as Label
		if child is HBoxContainer:
			label = child.get_child(0) as Label
		if label == null or not label.visible or label.text.strip_edges().is_empty():
			continue
		var font: Font = label.get_theme_font("font")
		var px: int = label.get_theme_font_size("font_size")
		var start: float = (label.get_global_position() - ledger.get_global_position()).x
		start += label.get_theme_stylebox("normal").get_margin(SIDE_LEFT)
		least = minf(least, start + WordBox.bearings(font, px, label.text.left(1)).x)
	return (least if is_finite(least) else 0.0) - TableDesk.DESK.ledger_margin_gap


## The baselines of a label's lines, top to bottom, in root's coordinates; none for a label
## that is not shown or says nothing.
static func of_label(label: Label, root: Control) -> PackedFloat64Array:
	var made: PackedFloat64Array = []
	if not label.is_visible_in_tree() or label.text.strip_edges().is_empty():
		return made
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var pitch: float = font.get_height(px) + label.get_theme_constant("line_spacing")
	var lines: int = maxi(label.get_line_count(), 1)
	var top: float = _top_in(label, root) + label.get_theme_stylebox("normal").get_margin(SIDE_TOP)
	var spare: float = label.size.y - label.get_minimum_size().y
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			top += spare / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			top += spare
	for line: int in lines:
		made.append(top + line * pitch + font.get_ascent(px))
	return made


## The baselines of a play list's lines, in root's coordinates. Its paragraphs alternate:
## who played what, in head_faces, then the sum, in sum_faces; each line's baseline stands
## the tallest ascent of its faces under the line's top.
static func of_plays(
	plays: RichTextLabel, root: Control, head_ascent: float, sum_ascent: float
) -> PackedFloat64Array:
	var made: PackedFloat64Array = []
	if not plays.is_visible_in_tree() or plays.get_parsed_text().is_empty():
		return made
	var top: float = _top_in(plays, root) + plays.get_theme_stylebox("normal").get_margin(SIDE_TOP)
	for line: int in plays.get_line_count():
		var first: int = plays.get_line_range(line).x
		var sum: bool = plays.get_character_paragraph(first) % 2 == 1
		made.append(top + plays.get_line_offset(line) + (sum_ascent if sum else head_ascent))
	return made


## The tallest ascent of fonts at px.
static func ascent(fonts: Array[Font], px: int) -> float:
	var most: float = 0.0
	for font: Font in fonts:
		most = maxf(most, font.get_ascent(px))
	return most


## Inks a rule from one point to another on canvas: strokes of uneven weight that wander a
## little and now and then break, more so as the stage wears the page. key picks its
## unevenness, so a rule is drawn the same every time.
static func ink(
	canvas: CanvasItem, from: Vector2, to: Vector2, colour: Color, width: float, key: int
) -> void:
	var desk: DeskTop = TableDesk.DESK
	var worn: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	var shade: Color = BowlGrime.faded(colour, worn).lerp(BowlGrime.TEA, 0.35 * worn)
	shade.a = colour.a * lerpf(1.0, desk.ledger_rule_fade, worn)
	var gaps: float = lerpf(desk.ledger_rule_breaks.x, desk.ledger_rule_breaks.y, worn)
	var wander: float = lerpf(desk.ledger_rule_wander.x, desk.ledger_rule_wander.y, worn)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + key * 7919
	var length: float = from.distance_to(to)
	var along: Vector2 = (to - from) / maxf(length, 1.0)
	var across: Vector2 = Vector2(-along.y, along.x)
	var steps: int = maxi(ceili(length / STROKE), 1)
	var last: Vector2 = from + across * rng.randf_range(-wander, wander)
	for step: int in steps:
		var next: Vector2 = from + along * length * (step + 1) / steps
		next += across * rng.randf_range(-wander, wander)
		var weight: float = width * rng.randf_range(0.7, 1.15)
		var stroke: Color = Color(shade, shade.a * rng.randf_range(0.55, 1.0))
		if rng.randf() >= gaps:
			canvas.draw_line(last, next, stroke, weight, true)
		last = next


## Inks the ledger's page: a hairline under every line, heavier under the totals and
## heaviest under the title, the column rule from the title's rule to the totals', and the
## margin rule down the page.
static func draw(ledger: Ledger) -> void:
	var desk: DeskTop = TableDesk.DESK
	var lines: PackedFloat64Array = ledger.rule_ys()
	if lines.is_empty():
		return
	var heads: Vector2 = ledger.head_rules()
	var transfers: PackedFloat64Array = transfer_rules(ledger)
	var left: float = ledger.margin_x()
	for line: int in lines.size():
		var y: float = lines[line]
		var width: float = desk.ledger_rule_width.x
		if is_equal_approx(y, heads.y) or _among(y, transfers):
			width = desk.ledger_rule_width.y
		if is_equal_approx(y, heads.x):
			width = desk.ledger_rule_width.z
		var from: Vector2 = Vector2(left, y)
		ink(ledger, from, Vector2(ledger.size.x, y), desk.ledger_rule_ink, width, line)
	var column: float = ledger.column_x()
	var ruled: Color = desk.ledger_rule_ink
	var thin: float = desk.ledger_rule_width.x
	ink(ledger, Vector2(column, heads.x), Vector2(column, heads.y), ruled, thin, lines.size())
	var foot: float = maxf(ledger.room, ledger.size.y)
	var top: Vector2 = Vector2(left, -desk.ledger_margin_gap)
	var red: Color = desk.ledger_margin_ink
	ink(ledger, top, Vector2(left, foot), red, thin, lines.size() + 1)


## The baseline of every line written on a ledger's page, top to bottom, in its own
## coordinates: the title, the heads and the rows, then each line of the plays.
static func baselines(ledger: Ledger) -> PackedFloat64Array:
	var made: PackedFloat64Array = []
	for child: Node in ledger.get_children():
		if child == ledger.plays:
			made.append_array(_plays_lines(ledger))
		elif child is Label:
			made.append_array(of_label(child as Label, ledger))
		elif child is HBoxContainer:
			made.append_array(of_label(child.get_child(0) as Label, ledger))
	return made


## The baselines of a ledger's plays, in its own coordinates.
static func _plays_lines(ledger: Ledger) -> PackedFloat64Array:
	var faces: Array[Font] = [ScreenKit.TYPEWRITER, ScreenKit.TYPEWRITER_BOLD]
	var head: float = ascent(faces, TextSize.px(Ledger.PLAY_SIZE))
	var sums: Array[Font] = [load(Ledger.SUM_FACE) as Font, load(Ledger.SCORE_FACE) as Font]
	var sum: float = maxf(head, ascent(sums, TextSize.px(Ledger.SUM_SIZE)))
	return of_plays(ledger.plays, ledger, head, sum)


## Where a ledger's plays close above a transfer, the round's stakes (ADR 0047): the rule
## under the line before its head, inked as heavy as the one closing the totals, so the
## row reads apart from the plays. None for a transfer with no play above it.
static func transfer_rules(ledger: Ledger) -> PackedFloat64Array:
	var made: PackedFloat64Array = []
	var plays: RichTextLabel = ledger.plays
	var lines: PackedFloat64Array = _plays_lines(ledger)
	var paragraphs: PackedStringArray = plays.get_parsed_text().split("\n")
	var last: int = -1
	for line: int in lines.size():
		var paragraph: int = plays.get_character_paragraph(plays.get_line_range(line).x)
		var opens: bool = paragraph != last and paragraph % 2 == 0 and line > 0
		if opens and LedgerLines.is_transfer(paragraphs[paragraph]):
			made.append(lines[line - 1] + TableDesk.DESK.ledger_rule_drop)
		last = paragraph
	return made


static func _among(y: float, ys: PackedFloat64Array) -> bool:
	for each: float in ys:
		if is_equal_approx(y, each):
			return true
	return false


## Where each of lines' rules is inked: ledger_rule_drop under its baseline.
static func rules_under(lines: PackedFloat64Array) -> PackedFloat64Array:
	var made: PackedFloat64Array = lines.duplicate()
	for line: int in made.size():
		made[line] += TableDesk.DESK.ledger_rule_drop
	return made


## Where a ledger's two heavier rules are inked: under its title (x), its first line, and
## under its last row of totals (y), the last row that ends in a score.
static func head_rules(ledger: Ledger) -> Vector2:
	var title: PackedFloat64Array = of_label(ledger.get_child(0) as Label, ledger)
	var last: PackedFloat64Array = title
	for child: Node in ledger.get_children():
		if child is HBoxContainer and (child as Control).visible:
			var lines: PackedFloat64Array = of_label(child.get_child(0) as Label, ledger)
			last = lines if not lines.is_empty() else last
	var under: Vector2 = Vector2(title[-1], last[-1]) if not title.is_empty() else Vector2.ZERO
	return under + Vector2.ONE * TableDesk.DESK.ledger_rule_drop


## How wide the score column is for the widest score at px: the score and the gap to
## the column rule.
static func score_width(widest: String, px: int) -> float:
	var font: Font = ScreenKit.TYPEWRITER_BOLD
	var across: float = font.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return ceilf(across) + TableDesk.DESK.ledger_column_gap


## The string key of the Commons pool's head in a row across wide beside score: its full
## name where that holds one line in the heads' type, else its short one, so the head never
## breaks and "pool" never reads as a household's name (ADR 0046).
static func pool_head(row: HBoxContainer, score: Label, across: float) -> String:
	var room: float = across - score.get_combined_minimum_size().x
	room -= row.get_theme_constant("separation")
	var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	var full: String = TranslationServer.translate("ledger.commons").to_upper()
	var face: Font = CommonsTheme.tracked()
	var wide: float = face.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return "ledger.commons" if wide <= room else "ledger.commons_short"


## Stands a row's score on the last line of its words, baseline to baseline.
static func align_score(words: Label, score: Label) -> void:
	var lines: PackedFloat64Array = of_label(words, words)
	if lines.is_empty():
		return
	var px: int = score.get_theme_font_size("font_size")
	var drop: float = maxf(lines[-1] - score.get_theme_font("font").get_ascent(px), 0.0)
	var style: StyleBoxEmpty = score.get_theme_stylebox("normal")
	if absf(style.content_margin_top - drop) > 0.25:
		style.content_margin_top = drop
		score.update_minimum_size()


## Keeps score's ink on the column's right edge whatever figure it ends in: its right margin
## is ledger_score_inset less how far short of its advance that figure's ink ends, set again
## whenever it is drawn, so a 5 ends where a 6 does.
static func hold_edge(score: Label) -> void:
	# Held weakly: the call comes after the draw, by when the table may have freed it.
	var held: WeakRef = weakref(score)
	var edge: Callable = func() -> void:
		var found: Object = held.get_ref()
		if found is Label:
			_ink_edge(found as Label)
	score.draw.connect(edge.call_deferred)


static func _ink_edge(score: Label) -> void:
	if score.text.is_empty():
		return
	var px: int = score.get_theme_font_size("font_size")
	var short: float = WordBox.bearings(score.get_theme_font("font"), px, score.text.right(1)).y
	var margin: float = TableDesk.DESK.ledger_score_inset - short
	var style: StyleBox = score.get_theme_stylebox("normal")
	if absf(style.content_margin_right - margin) > 0.1:
		style.content_margin_right = margin


## Shows each of the ledger's lines whole or not at all under a sheet's paper lying at
## over on screen: a line the paper comes up over is put out, the rest shown. An empty
## rect shows them all.
static func cover(ledger: Ledger, over: Rect2) -> void:
	for node: Node in ledger.get_children():
		var line: Control = node as Control
		if line != null:
			var under: bool = over.has_area() and line.get_global_rect().intersects(over)
			line.modulate.a = 0.0 if under else 1.0


## How far a node's top stands below root's, in root's coordinates.
static func _top_in(item: Control, root: Control) -> float:
	return (root.get_global_transform().affine_inverse() * item.get_global_position()).y
