class_name RunningHead
extends Control
## The Rules booklet's running head (fix 16), printed at the head of its left page as a
## booklet prints one: the three parts' names in the booklet's small capitals, a centred dot
## between each two. The open part's name is in full ink with a printed rule under it, its
## word's whole width at twice a link's weight, in the same full ink (fix 17: a short rule
## left it the least marked of the three in grayscale); the others are in the page's faded
## ink, underlined as a keyword link is, at one pixel in that faded ink. Under the hand or
## the focus a link's name and its underline ink full. Each name is a flat button that
## turns to its part from the pointer, the keys or the pad, in the order they read. It is
## print: no box and no paper of its own. Where the three do not fit the page's measure,
## the line breaks after a dot and the next line starts flush, as the page's other lines
## do.

## A name was pressed: the part it names, counted from 0.
signal chosen(part: int)

## Between a name and the dot after it, each side, as the words' own spaces.
const DOT: String = " · "
## A link's underline, in pixels: a hairline under the open part's heavier rule.
const LINK_WEIGHT: float = 1.0
## The rules are printed in strokes this long, each pressed a little unevenly.
const STROKE: float = 6.0
## How much ink a stroke may lack on a clean page.
const PRESS: float = 0.15
## The share of strokes lost on the most worn page.
const LOST: float = 0.2
## The seed the rules' press is drawn from.
const SEED: int = 3131

var _names: Array[Button] = []
var _dots: Array[Label] = []
var _open: int = -1
var _desk: DeskTop = TableDesk.DESK


## Prints the parts named by keys in the booklet's small capitals, base_size at Standard.
func _init(keys: PackedStringArray, base_size: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flat: StyleBoxEmpty = StyleBoxEmpty.new()
	for index: int in keys.size():
		var name_button: Button = Button.new()
		name_button.text = TranslationServer.translate(keys[index]).to_upper()
		name_button.theme_type_variation = CommonsTheme.GHOST
		name_button.add_theme_font_size_override("font_size", TextSize.px(base_size))
		for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
			name_button.add_theme_stylebox_override(state, flat)
		name_button.focus_mode = Control.FOCUS_ALL
		name_button.pressed.connect(chosen.emit.bind(index))
		for changed: Signal in [
			name_button.mouse_entered,
			name_button.mouse_exited,
			name_button.focus_entered,
			name_button.focus_exited,
		]:
			# The button knows it is under the hand only after its own signal is sent.
			changed.connect(_ink, CONNECT_DEFERRED)
		add_child(name_button)
		_names.append(name_button)
		if index < keys.size() - 1:
			var dot: Label = ScreenKit.label(DOT, base_size, ScreenKit.FAINT_INK)
			dot.autowrap_mode = TextServer.AUTOWRAP_OFF
			add_child(dot)
			_dots.append(dot)
	_ink()


## Marks part as the open one, -1 for none.
func open(part: int) -> void:
	_open = part
	_ink()


## The part marked open, -1 for none, for tests.
func open_part() -> int:
	return _open


## The names, in the parts' order.
func names() -> Array[Button]:
	return _names


## Lays the names in lines no wider than width, each name with the dot after it, and
## returns how tall the head stands.
func lay(width: float) -> float:
	var at: Vector2 = Vector2.ZERO
	var line_tall: float = 0.0
	for index: int in _names.size():
		var name_button: Button = _names[index]
		var unit: float = name_button.get_combined_minimum_size().x
		var dot: Label = _dots[index] if index < _dots.size() else null
		if dot != null:
			unit += dot.get_combined_minimum_size().x
		line_tall = maxf(line_tall, name_button.get_combined_minimum_size().y)
		if at.x > 0.0 and at.x + unit > width:
			at = Vector2(0.0, at.y + line_tall + _desk.leading)
		name_button.position = at
		name_button.size = name_button.get_combined_minimum_size()
		at.x += name_button.size.x
		if dot != null:
			dot.position = Vector2(at.x, at.y)
			dot.size = dot.get_combined_minimum_size()
			at.x += dot.size.x
	size = Vector2(width, at.y + line_tall)
	queue_redraw()
	return size.y


func _ink() -> void:
	for index: int in _names.size():
		var name_button: Button = _names[index]
		var full: bool = index == _open or _touched(name_button)
		var ink: Color = ScreenKit.INK if full else ScreenKit.FAINT_INK
		for state: String in [
			"font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"
		]:
			name_button.add_theme_color_override(state, ink)
		name_button.add_theme_color_override("font_focus_color", ink)
	queue_redraw()


func _touched(name_button: Button) -> bool:
	return name_button.has_focus() or name_button.is_hovered()


## The rule under the name of part index, in this head's pixels: its words' width, from
## the font's underline down by its weight; the open part's at head_rule's weight, a link's
## at LINK_WEIGHT.
func rule_box(index: int) -> Rect2:
	var name_button: Button = _names[index]
	var font: Font = name_button.get_theme_font("font")
	var px: int = name_button.get_theme_font_size("font_size")
	var words: float = font.get_string_size(name_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box: Rect2 = Rect2(name_button.position, name_button.size)
	var baseline: float = box.position.y + (box.size.y - font.get_height(px)) / 2.0
	baseline += font.get_ascent(px)
	var weight: float = _desk.head_rule.y if index == _open else LINK_WEIGHT
	var top: float = roundf(baseline + font.get_underline_position(px))
	var wide: float = words * (_desk.head_rule.x if index == _open else 1.0)
	return Rect2(box.get_center().x - wide / 2.0, top, wide, weight)


## The ink of the rule under the name of part index: the name's own, full on the open part
## and on a name under the hand or the focus, faint on the other links.
func rule_ink(index: int) -> Color:
	return BowlGrime.faded(_names[index].get_theme_color("font_color"), _worn())


func _worn() -> float:
	return inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())


# Under each name its rule, as a press prints it: in strokes a little unevenly inked, and
# with strokes lost as the village wears the page.
func _draw() -> void:
	var worn: float = _worn()
	for index: int in _names.size():
		var rule: Rect2 = rule_box(index)
		var ink: Color = rule_ink(index)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = SEED + index
		var at: float = rule.position.x
		while at < rule.end.x:
			var piece: float = minf(STROKE, rule.end.x - at)
			var pressed: Color = Color(ink, ink.a * rng.randf_range(1.0 - PRESS, 1.0))
			if rng.randf() >= LOST * worn:
				draw_rect(Rect2(at, rule.position.y, piece, rule.size.y), pressed)
			at += piece
