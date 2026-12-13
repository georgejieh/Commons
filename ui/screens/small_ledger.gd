class_name SmallLedger
extends PanelContainer
## Slip showing the true figures at the final corruption stage, when every other figure on
## screen reads as a success. Figures that went dark show "None reported" here too. It is
## hidden at every other stage. The table and both shops each hold one.

## Font size of the figures at the standard text size.
const LINE_SIZE: int = 16
## Padding inside the slip in pixels: horizontal (x) and vertical (y).
const MARGIN: Vector2i = Vector2i(16, 8)
## Grime salt for the table's slip.
const TABLE_SALT: int = 3
## Grime salt for the shops' slips; differs from the table's so the slips look different.
const SHOP_SALT: int = 5
## Number of figure lines on the slip.
const LINES: int = 4

## Grime salt of this slip, set by the last `show_table` or `show_shop` call.
var salt: int = 0
var _grid: GridContainer = GridContainer.new()


func _init(pairs_per_row: int = 1) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margins: StyleBoxEmpty = StyleBoxEmpty.new()
	margins.content_margin_left = MARGIN.x
	margins.content_margin_right = MARGIN.x
	margins.content_margin_top = MARGIN.y
	margins.content_margin_bottom = MARGIN.y + 6
	add_theme_stylebox_override("panel", margins)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_typed(tr("ledger.books.title").to_upper(), true))
	_grid.columns = pairs_per_row * 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 0)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Labels are created once and rewritten later, so updates add no nodes.
	for _line: int in LINES:
		_grid.add_child(_typed("", true))
		_grid.add_child(_typed("", false))
	column.add_child(_grid)
	add_child(column)
	visible = false


## Keeps the slip within `max_width`: if name and figure side by side are too wide (as at
## larger text sizes), the figure goes under its name. Text is never shrunk.
func fit_across(max_width: float) -> void:
	var pairs: int = _grid.columns
	_grid.columns = 2
	if get_combined_minimum_size().x > max_width:
		_grid.columns = 1
	if _grid.columns != pairs:
		update_minimum_size()


## Shows the table's figures: the Quota, both meters and the coupons.
func show_table(state: RunView, target: float) -> void:
	salt = TABLE_SALT
	if not _shows():
		return
	var quota: String = ShownFigures.ledger_quota(state, state.set_progress(), target)
	_write(0, tr("keyword.quota.name"), quota)
	_write(1, tr("meter.famine"), _meter(state, RunCorrections.FAMINE, state.famine()))
	var denunciation: String = _meter(state, RunCorrections.DENUNCIATION, state.denunciation())
	_write(2, tr("meter.denunciation"), denunciation)
	_write(3, tr("summary.coupons_label"), str(state.coupons()))


## Shows a shop's figures: the coupons and the three meters.
func show_shop(state: RunView) -> void:
	salt = SHOP_SALT
	if not _shows():
		return
	_write(0, tr("summary.coupons_label"), str(state.coupons()))
	var resentment: String = _meter(state, RunCorrections.RESENTMENT, state.resentment())
	_write(1, tr("keyword.resentment.name"), resentment)
	_write(2, tr("meter.famine"), _meter(state, RunCorrections.FAMINE, state.famine()))
	var denunciation: String = _meter(state, RunCorrections.DENUNCIATION, state.denunciation())
	_write(3, tr("meter.denunciation"), denunciation)


## Every line as "name value", for tests; empty while the slip is hidden.
func texts() -> PackedStringArray:
	var lines: PackedStringArray = []
	if not visible:
		return lines
	for index: int in range(0, _grid.get_child_count(), 2):
		var label_cell: Label = _grid.get_child(index)
		var value: Label = _grid.get_child(index + 1)
		lines.append("%s %s" % [label_cell.text, value.text])
	return lines


func _shows() -> bool:
	visible = ShownFigures.all_success()
	if visible:
		queue_redraw()
	return visible


func _write(line: int, label_text: String, value: String) -> void:
	(_grid.get_child(line * 2) as Label).text = label_text
	(_grid.get_child(line * 2 + 1) as Label).text = value


func _meter(state: RunView, figure: String, value: int) -> String:
	return ShownFigures.ledger_meter(state, figure, value)


func _typed(text: String, bold: bool) -> Label:
	var line: Label = Label.new()
	line.text = text
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override(
		"font", ScreenKit.TYPEWRITER_BOLD if bold else ScreenKit.TYPEWRITER
	)
	line.add_theme_font_size_override("font_size", TextSize.px(LINE_SIZE))
	line.add_theme_color_override("font_color", BowlGrime.faded(ScreenKit.INK, BowlGrime.wear()))
	return line


func _draw() -> void:
	PaperTicket.draw(self, Rect2(Vector2.ZERO, size), BowlGrime.wear(), salt, ScreenKit.FAINT_INK)
