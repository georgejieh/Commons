class_name RegisterBook
extends Control
## The household register lying open on the glass. The left page lists the village's families
## in two columns, each on a ruled line with a small red seal mark at its end; the right page
## heads "Your family's name" in red and holds the line the name is written on, with the reason
## a name is refused written on the lines under it. The rules, the marks and the lit line's wash
## are inked by code, so words sit on their rules at every text size, and wear with the art.

## Seed for the rules' and marks' unevenness; differs from the ledger's.
const SEED: int = 7207

## The village's families' entries, in the village's order: first column, then second.
var entries: Array[Label] = []
## The name written on the line.
var field: LineEdit = LineEdit.new()
## The reason the name is refused, written under the line, or empty.
var note: Label
## When valid, lit.call() returns whether the line is the lit thing.
var lit: Callable = Callable()
## True once the stamp has sealed the name on the line.
var sealed: bool = false:
	set(value):
		sealed = value
		queue_redraw()
## The entry marked as holding the refused name, or -1.
var refused: int = -1:
	set(value):
		refused = value
		queue_redraw()

var _layout: RegisterLayout = ArrivalDesk.LAYOUT
var _art: Texture2D = RoomKit.art(RoomParts.REGISTER)
var _head: Label
var _title: Label
## Draws only its soft shadow, which is the lit line's wash.
var _wash: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = _art.get_size()
	_wash.bg_color = Color.TRANSPARENT
	_wash.set_corner_radius_all(roundi(_layout.wash_feather))
	_head = ScreenKit.label(tr("surname.eyebrow").to_upper(), _layout.head_size, _ink())
	_title = ScreenKit.label(tr("surname.title"), _layout.title_size, _red())
	_title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	for words: Label in [_head, _title]:
		words.autowrap_mode = TextServer.AUTOWRAP_OFF
		add_child(words)
	for family: FamilyDef in RunDefaults.VILLAGE.families:
		var entry: Label = ScreenKit.label(tr(family.name_key), _layout.entry_size, _ink())
		entry.autowrap_mode = TextServer.AUTOWRAP_OFF
		entry.clip_text = true
		entries.append(entry)
		add_child(entry)
	_set_up_field()
	note = ScreenKit.label("", _layout.note_size, _ink())
	add_child(note)
	_lay()


## The y position of ruled line `index`, the same on both pages, in the book's pixels.
func rule_y(index: int) -> float:
	return _layout.left_page.position.y + _layout.head_room + index * _layout.rule_pitch


## The left and right ends of column `column`'s rules on the left page.
func column_span(column: int) -> Vector2:
	var page: Rect2 = _layout.left_page
	var wide: float = (page.size.x - _layout.column_gap) / 2.0
	var left: float = page.position.x + column * (wide + _layout.column_gap)
	return Vector2(left, left + wide)


## The rect of the seal mark at the end of entry `index`'s line.
func entry_mark(index: int) -> Rect2:
	var span: Vector2 = column_span(floori(float(index) / _layout.column_rows))
	var side: float = _layout.entry_mark
	var foot: float = rule_y(index % _layout.column_rows) - _layout.mark_gap / 2.0
	return Rect2(span.y - side, foot - side, side, side)


## The rect of the mark the stamp leaves at the end of the name's line.
func name_mark() -> Rect2:
	var page: Rect2 = _layout.right_page
	var side: float = _layout.name_mark
	var foot: float = rule_y(_layout.name_rule) - _layout.mark_gap / 2.0
	return Rect2(page.end.x - side, foot - side, side, side)


## The left and right page's writing room, in the book's pixels.
func pages() -> Array[Rect2]:
	return [_layout.left_page, _layout.right_page]


## The gutter's column, in the book's pixels.
func gutter() -> float:
	return _layout.gutter


## The book's painted pixels, in its own pixels.
func painted() -> Rect2:
	return ArtSilhouette.used(_art)


## The heads of both pages, for tests.
func heads() -> Array[Label]:
	return [_head, _title]


func _set_up_field() -> void:
	field.max_length = Surnames.LONGEST
	field.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	field.add_theme_font_size_override("font_size", TextSize.px(_layout.name_size))
	for style: String in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var ink: Color = BowlGrime.faded(ScreenKit.TICKET_INK, BowlGrime.wear())
	for color_name: String in ["font_color", "font_selected_color", "caret_color"]:
		field.add_theme_color_override(color_name, ink)
	field.add_theme_color_override("font_uneditable_color", ink)
	field.add_theme_color_override("selection_color", Color(ScreenKit.PICKED, 0.3))
	field.focus_entered.connect(queue_redraw)
	field.focus_exited.connect(queue_redraw)
	add_child(field)


## Sets every word's size and puts it on its rule.
func _lay() -> void:
	var page: Rect2 = _layout.left_page
	var right: Rect2 = _layout.right_page
	for index: int in entries.size():
		var span: Vector2 = column_span(floori(float(index) / _layout.column_rows))
		var wide: float = span.y - span.x - _layout.entry_mark - _layout.mark_gap
		_on_rule(entries[index], span.x, rule_y(index % _layout.column_rows), wide)
	var line: float = rule_y(_layout.name_rule)
	var room: float = right.size.x - _layout.name_mark - _layout.mark_gap
	_on_rule(field, right.position.x, line, room)
	_above(_head, entries[0], page, _layout.head_gap.x)
	_above(_title, field, right, _layout.head_gap.y)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font: Font = note.get_theme_font("font")
	var px: int = note.get_theme_font_size("font_size")
	note.add_theme_constant_override("line_spacing", int(_layout.rule_pitch - font.get_height(px)))
	_on_rule(note, right.position.x, line + _layout.rule_pitch, right.size.x)


## Places `words` with its first baseline just above the rule at `line`, from `left`, `wide`
## pixels wide.
func _on_rule(words: Control, left: float, line: float, wide: float) -> void:
	var font: Font = words.get_theme_font("font")
	var px: int = words.get_theme_font_size("font_size")
	var baseline: float = line - TableDesk.DESK.ledger_rule_drop
	words.position = Vector2(left, baseline - font.get_ascent(px))
	words.size = Vector2(wide, font.get_height(px))


## Places the head `words` across `page` with its baseline `gap` above the top of `under`, so
## the two keep their distance at every text size.
func _above(words: Label, under: Control, page: Rect2, gap: float) -> void:
	var font: Font = words.get_theme_font("font")
	var px: int = words.get_theme_font_size("font_size")
	words.position = Vector2(page.position.x, under.position.y - gap - font.get_ascent(px))
	words.size = Vector2(page.size.x, font.get_height(px))


func _draw() -> void:
	RoomShadow.draw(get_canvas_item(), painted(), RoomShadow.Kind.STANDS)
	draw_texture(_art, Vector2.ZERO)
	var line_lit: bool = lit.is_valid() and bool(lit.call())
	if line_lit:
		_draw_wash()
	_draw_rules(line_lit)
	for index: int in entries.size():
		_mark(entry_mark(index), index)
	if refused >= 0:
		_draw_refused(refused)
	if sealed:
		_mark(name_mark(), entries.size())


## Lays the lit line's wash on the paper under the name, fading out at its edges.
func _draw_wash() -> void:
	var page: Rect2 = _layout.right_page
	var line: float = rule_y(_layout.name_rule)
	var reach: Vector2 = _layout.wash_reach
	var feather: float = _layout.wash_feather
	var full: Rect2 = Rect2(
		page.position.x, line - reach.x + feather, page.size.x, reach.x + reach.y - 2.0 * feather
	)
	_wash.shadow_color = BowlGrime.faded(_layout.wash, BowlGrime.wear())
	_wash.shadow_size = roundi(feather)
	_wash.draw(get_canvas_item(), full)


func _draw_rules(line_lit: bool) -> void:
	var desk: DeskTop = TableDesk.DESK
	var rule_ink: Color = desk.ledger_rule_ink
	var width: float = desk.ledger_rule_width.x
	for column: int in 2:
		var span: Vector2 = column_span(column)
		for row: int in _layout.column_rows:
			var line: float = rule_y(row)
			var key: int = SEED + column * 31 + row
			LedgerRules.ink(
				self, Vector2(span.x, line), Vector2(span.y, line), rule_ink, width, key
			)
	var page: Rect2 = _layout.right_page
	for row: int in range(_layout.name_rule, _layout.rules):
		var line: float = rule_y(row)
		var from: Vector2 = Vector2(page.position.x, line)
		if line_lit and row == _layout.name_rule:
			from.y += _heavy_drop()
			var to: Vector2 = Vector2(page.end.x, from.y)
			LedgerRules.ink(self, from, to, ScreenKit.INK, _layout.lit_rule, SEED + 97 + row)
			continue
		LedgerRules.ink(self, from, Vector2(page.end.x, line), rule_ink, width, SEED + 97 + row)


## How far under a ruled line a heavier stroke is centred, so its upper edge lies where the
## line's does and words keep their distance from it.
func _heavy_drop() -> float:
	return (_layout.lit_rule - TableDesk.DESK.ledger_rule_width.x) / 2.0


## Marks entry `index` as holding the refused name: a heavier underline, and a small cross
## before its seal mark, level with it.
func _draw_refused(index: int) -> void:
	var span: Vector2 = column_span(floori(float(index) / _layout.column_rows))
	var line: float = rule_y(index % _layout.column_rows)
	var mark: Rect2 = entry_mark(index)
	var end: float = mark.position.x - _layout.mark_gap
	var under: float = line + _heavy_drop()
	draw_line(Vector2(span.x, under), Vector2(end, under), _ink(), _layout.lit_rule, true)
	var arm: float = _layout.cross_wide / 2.0
	var centre: Vector2 = Vector2(end - arm, mark.get_center().y)
	# Two pen strokes, neither quite straight nor the same weight.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + index
	for turn: float in [1.0, -1.0]:
		var reach: Vector2 = Vector2(arm, arm * turn)
		var from: Vector2 = centre - reach + _nudge(rng)
		var weight: float = _layout.lit_rule * rng.randf_range(0.7, 1.0)
		draw_line(from, centre + reach + _nudge(rng), _ink(), weight, true)


## A pen's unsteadiness at one end of a short stroke.
func _nudge(rng: RandomNumberGenerator) -> Vector2:
	var most: float = _layout.cross_wide / 8.0
	return Vector2(rng.randf_range(-most, most), rng.randf_range(-most, most))


## Draws a small worn seal mark filling `rect`, turned a little by `key`.
func _mark(rect: Rect2, key: int) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var bare: float = font.get_string_size("", HORIZONTAL_ALIGNMENT_LEFT, -1, 1).y
	var pad: Vector2 = Vector2(rect.size.x / 2.0, (rect.size.y - bare) / 2.0)
	var tilt: float = _layout.mark_tilt * (1.0 if key % 2 == 0 else -1.0)
	var ink: Color = OfficeStamp.inked(ScreenKit.SEAL)
	OfficeStamp.band(self, rect.get_center(), tilt, "", 1, ink, pad, SEED + key)


func _ink() -> Color:
	return BowlGrime.faded(ScreenKit.INK, BowlGrime.wear())


func _red() -> Color:
	return BowlGrime.faded(ScreenKit.RED, BowlGrime.wear())
