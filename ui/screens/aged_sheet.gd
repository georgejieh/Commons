class_name AgedSheet
extends PanelContainer
## Card-stock sheet reachable by keyboard, gamepad and mouse: an item to read, a choice to
## pick, or a blank sheet with only a line saying when a locked item opens. It draws foxing
## and stains that increase with corruption stage. A choosable sheet emits `chosen` on click
## or accept; the chosen sheet is ringed in red ink and the focused one in gold.

## Sent when a choosable sheet is clicked or an accept key is pressed on it.
signal chosen

## Seed for the foxing and stains; the sheet's index is added so each sheet looks the same
## every time.
const SEED: int = 8317
## Number of foxing specks at corruption stage 0 (x) and at the worst stage (y).
const SPECKS: Vector2i = Vector2i(6, 34)
## Card-stock margin inside the sheet, in pixels.
const PADDING: int = 20
## Size of the line on a locked sheet at the standard text size.
const LOCKED_SIZE: int = 18

## True when a click or accept press picks the sheet.
var choosable: bool = false
## True while this sheet is the picked one.
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()
## Index of this sheet, so each keeps its own stains.
var which: int = 0
var _column: VBoxContainer = VBoxContainer.new()


func _init(min_width: float = 0.0, sheet_index: int = 0) -> void:
	which = sheet_index
	custom_minimum_size = Vector2(min_width, 0)
	focus_mode = Control.FOCUS_ALL
	add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	_column.add_theme_constant_override("separation", 8)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## Returns a blank sheet for a locked item showing only `line`, which is also its accessibility
## name.
static func blank(line: String, min_size: Vector2, sheet_index: int = 0) -> AgedSheet:
	var sheet: AgedSheet = AgedSheet.new(min_size.x, sheet_index)
	sheet.custom_minimum_size = min_size
	sheet.accessibility_name = line
	if not line.is_empty():
		var label: Label = ScreenKit.label(line, LOCKED_SIZE, ScreenKit.PAPER_EDGE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sheet.column().add_child(label)
	return sheet


## The container the sheet's content goes in.
func column() -> VBoxContainer:
	return _column


func _gui_input(event: InputEvent) -> void:
	if not choosable:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var clicked: bool = mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed("ui_accept"):
		accept_event()
		chosen.emit()


func _draw() -> void:
	var grime: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 131 * which
	var rect: Rect2 = Rect2(Vector2.ZERO, size).grow(-10.0)
	var speck: Color = Color(BowlGrime.TEA, 0.2 + 0.35 * grime)
	for _spot: int in roundi(lerpf(SPECKS.x, SPECKS.y, grime)):
		var speck_position: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		draw_circle(speck_position, rng.randf_range(0.6, 1.6), speck)
	var thumb: Vector2 = rect.position + Vector2(rng.randf_range(0.2, 0.8), 0.85) * rect.size
	draw_circle(
		thumb, minf(rect.size.x, rect.size.y) * 0.14, Color(BowlGrime.TEA, 0.05 + 0.1 * grime)
	)
	if grime > 0.5:
		var ring: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		var tea: Color = Color(BowlGrime.TEA, 0.18 * grime)
		draw_arc(ring, rect.size.x * 0.2, 0.0, TAU, 24, tea, 1.5 + grime, true)
	if selected:
		var ink: Color = BowlGrime.faded(ScreenKit.PICKED, grime)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-5.0), ink, false, 4.0)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-11.0), Color(ink, 0.6), false, 1.5)
	if has_focus():
		var gold: Color = Color(BowlGrime.aged(ScreenKit.FOCUS_RING, grime * 0.5), 0.9)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), gold, false, 3.0)
