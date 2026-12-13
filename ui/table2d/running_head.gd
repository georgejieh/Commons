class_name RunningHead
extends Control
## Header of the Rules booklet's left page: the part names in small capitals separated by
## dots. Each name is a flat button that opens its part. The open part is drawn in full ink
## with a heavier rule under it; the others are faded and underlined, and turn full ink on
## hover or focus. Wraps after a dot when the names exceed the width.

## Emitted when a name is pressed, with the index of its part.
signal chosen(part: int)

## Separator between two names: a dot with a space on each side.
const DOT: String = " · "
## Thickness in pixels of the underline of a name that is not open.
const LINK_WEIGHT: float = 1.0
## Length in pixels of one stroke of a rule.
const STROKE: float = 6.0
## Largest fraction of alpha a stroke may lose on a clean page.
const PRESS: float = 0.15
## Fraction of strokes left out at the highest wear.
const LOST: float = 0.2
## Seed for the random stroke variation.
const SEED: int = 3131

var _names: Array[Button] = []
var _dots: Array[Label] = []
var _open: int = -1
var _desk: DeskTop = TableDesk.DESK


## Creates one button per string key in `keys`, in capitals, at `base_size` for Standard text.
func _init(keys: PackedStringArray, base_size: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var empty_style: StyleBoxEmpty = StyleBoxEmpty.new()
	for index: int in keys.size():
		var name_button: Button = Button.new()
		name_button.text = TranslationServer.translate(keys[index]).to_upper()
		name_button.theme_type_variation = CommonsTheme.GHOST
		name_button.add_theme_font_size_override("font_size", TextSize.px(base_size))
		for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
			name_button.add_theme_stylebox_override(state, empty_style)
		name_button.focus_mode = Control.FOCUS_ALL
		name_button.pressed.connect(chosen.emit.bind(index))
		for state_signal: Signal in [
			name_button.mouse_entered,
			name_button.mouse_exited,
			name_button.focus_entered,
			name_button.focus_exited,
		]:
			# The button reports hover and focus only after its signal is emitted, so defer.
			state_signal.connect(_ink, CONNECT_DEFERRED)
		add_child(name_button)
		_names.append(name_button)
		if index < keys.size() - 1:
			var dot: Label = ScreenKit.label(DOT, base_size, ScreenKit.FAINT_INK)
			dot.autowrap_mode = TextServer.AUTOWRAP_OFF
			add_child(dot)
			_dots.append(dot)
	_ink()


## Marks `part` as the open one; -1 for none.
func open(part: int) -> void:
	_open = part
	_ink()


## Returns the open part, or -1 for none. Used by tests.
func open_part() -> int:
	return _open


## Returns the name buttons in part order.
func names() -> Array[Button]:
	return _names


## Positions the names in lines no wider than `width`, each with the dot after it, and
## returns the resulting height.
func lay(width: float) -> float:
	var cursor: Vector2 = Vector2.ZERO
	var line_height: float = 0.0
	for index: int in _names.size():
		var name_button: Button = _names[index]
		var unit: float = name_button.get_combined_minimum_size().x
		var dot: Label = _dots[index] if index < _dots.size() else null
		if dot != null:
			unit += dot.get_combined_minimum_size().x
		line_height = maxf(line_height, name_button.get_combined_minimum_size().y)
		if cursor.x > 0.0 and cursor.x + unit > width:
			cursor = Vector2(0.0, cursor.y + line_height + _desk.leading)
		name_button.position = cursor
		name_button.size = name_button.get_combined_minimum_size()
		cursor.x += name_button.size.x
		if dot != null:
			dot.position = Vector2(cursor.x, cursor.y)
			dot.size = dot.get_combined_minimum_size()
			cursor.x += dot.size.x
	size = Vector2(width, cursor.y + line_height)
	queue_redraw()
	return size.y


func _ink() -> void:
	for index: int in _names.size():
		var name_button: Button = _names[index]
		var is_full: bool = index == _open or _touched(name_button)
		var ink: Color = ScreenKit.INK if is_full else ScreenKit.FAINT_INK
		for state: String in [
			"font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"
		]:
			name_button.add_theme_color_override(state, ink)
		name_button.add_theme_color_override("font_focus_color", ink)
	queue_redraw()


func _touched(name_button: Button) -> bool:
	return name_button.has_focus() or name_button.is_hovered()


## Returns the rule under the name of part `index` in local pixels. It spans the name's text
## at the font's underline position; the open part uses `head_rule` for width and weight,
## the others use LINK_WEIGHT.
func rule_box(index: int) -> Rect2:
	var name_button: Button = _names[index]
	var font: Font = name_button.get_theme_font("font")
	var px: int = name_button.get_theme_font_size("font_size")
	var text_width: float = (
		font.get_string_size(name_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	)
	var box: Rect2 = Rect2(name_button.position, name_button.size)
	var baseline: float = box.position.y + (box.size.y - font.get_height(px)) / 2.0
	baseline += font.get_ascent(px)
	var weight: float = _desk.head_rule.y if index == _open else LINK_WEIGHT
	var top: float = roundf(baseline + font.get_underline_position(px))
	var rule_width: float = text_width * (_desk.head_rule.x if index == _open else 1.0)
	return Rect2(box.get_center().x - rule_width / 2.0, top, rule_width, weight)


## Returns the colour of the rule under part `index`: the name's own colour, faded by wear.
func rule_ink(index: int) -> Color:
	return BowlGrime.faded(_names[index].get_theme_color("font_color"), _worn())


func _worn() -> float:
	return inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())


# Draws each rule as separate strokes with uneven ink, dropping more strokes as wear rises.
func _draw() -> void:
	var wear: float = _worn()
	for index: int in _names.size():
		var rule: Rect2 = rule_box(index)
		var ink: Color = rule_ink(index)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = SEED + index
		var stroke_x: float = rule.position.x
		while stroke_x < rule.end.x:
			var piece: float = minf(STROKE, rule.end.x - stroke_x)
			var pressed: Color = Color(ink, ink.a * rng.randf_range(1.0 - PRESS, 1.0))
			if rng.randf() >= LOST * wear:
				draw_rect(Rect2(stroke_x, rule.position.y, piece, rule.size.y), pressed)
			stroke_x += piece
