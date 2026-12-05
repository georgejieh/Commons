class_name SeatSpeech
extends Label
## A villager's last words on their sheet. A line types out in step with the villager's
## voice, and a click shows the rest at once. The seat keeps the room of two lines of its
## type under the card, said or not, so the sheet never changes height; a line that would
## need a third is set smaller, down to the Standard size, as is every line where the
## left column steps the words down (ADR 0034). Its scrap is tucked under the card's foot,
## as wide as its words and as tall as its lines, the words centred on its flat paper
## (ADR 0046).

## The player skipped the line typing out, so its voice should stop.
signal skipped
## The line typing out finished or was skipped.
signal finished
## The room the seat keeps for the scrap changed with the most the words are set at.
signal room_changed

## The line's type at Standard.
const SIZE: int = 20
## How many lines the room holds; a line that would need more is set smaller.
const LINES: int = 2

## The most the words are set at, in pixels; 0 for the chosen text size's.
var _most: int = 0
## When each character of the current line shows, and how long it has been typing.
var _reveal: PackedFloat32Array = PackedFloat32Array()
var _typed: float = 0.0
## The widest the words may run before they wrap: the card's width less the scrap's
## margins.
var _measure: float = INF
var _desk: DeskTop = TableDesk.DESK


func _init() -> void:
	add_theme_font_size_override("font_size", TextSize.px(SIZE))
	add_theme_color_override("font_color", ScreenKit.INK)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	max_lines_visible = LINES
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	# Only a line still typing takes a click, to finish it; otherwise what lies under the
	# scrap, as the paperweight, is hit.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gui_input.connect(_on_input)


## A line that has said nothing is not typing.
func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_typed += delta
	var shown: int = maxi(0, visible_characters)
	while shown < _reveal.size() and _reveal[shown] <= _typed:
		shown += 1
	if shown >= _reveal.size():
		_finish()
	else:
		visible_characters = shown


## Shows a line. With reveal times from the voice plan it types out, one character at
## each time; without, it shows at once.
func say(line: String, reveal: PackedFloat32Array = PackedFloat32Array()) -> void:
	text = line
	_fit(line)
	_reveal = reveal
	_typed = 0.0
	visible_characters = -1 if reveal.is_empty() else 0
	set_process(not reveal.is_empty())
	mouse_filter = Control.MOUSE_FILTER_IGNORE if reveal.is_empty() else Control.MOUSE_FILTER_STOP


## Shows the rest of a line still typing out. True if one was.
func skip() -> bool:
	if not is_typing():
		return false
	_finish()
	skipped.emit()
	return true


## True while a line is still typing out.
func is_typing() -> bool:
	return is_processing()


## Characters of the current line shown so far.
func shown_characters() -> int:
	return text.length() if visible_characters < 0 else visible_characters


## Where the scrap lies under a card wide wide whose foot is at tall, in the seat's
## pixels: as wide as the words with scrap_side at each side, at least scrap_least and at
## most the card less scrap_from at each side, and as tall as its lines, its top
## scrap_hide under the card's foot.
func scrap_rect(wide: float, tall: float) -> Rect2:
	var most: float = wide - _desk.scrap_from * 2.0
	var px: int = get_theme_font_size("font_size")
	var margins: Vector4 = inset(px)
	if not is_equal_approx(_measure, most - margins.x - margins.z):
		_measure = most - margins.x - margins.z
		_fit(text)
		px = get_theme_font_size("font_size")
		margins = inset(px)
	var font: Font = get_theme_font("font")
	var block: Vector2 = font.get_multiline_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, _measure, px
	)
	var across: float = ceilf(block.x) + 2.0 + margins.x + margins.z
	across = clampf(across, _desk.scrap_least, most)
	var lines: int = clampi(roundi(block.y / font.get_height(px)), 1, LINES)
	var down: float = margins.y + lines_tall(lines, px) + margins.w
	return Rect2(_desk.scrap_from, tall - _desk.scrap_hide, across, down)


## Lays the scrap's margins round its words as they are set now and says where it lies,
## as scrap_rect.
func lay(wide: float, tall: float) -> Rect2:
	var at: Rect2 = scrap_rect(wide, tall)
	var paper: StyleBox = (get_parent() as Control).get_theme_stylebox("panel")
	var margins: Vector4 = inset(get_theme_font_size("font_size"))
	for side: int in 4:
		paper.set_content_margin(side as Side, margins[side])
	return at


## The scrap's margins round its words at px, left, top, right and foot: the top puts the
## first line's capitals scrap_cap_gap under the card's foot, the foot the last baseline
## scrap_base_gap over the torn edge.
func inset(px: int) -> Vector4:
	var font: Font = get_theme_font("font")
	var edge: Vector3 = _desk.scrap_edge
	var top: float = _desk.scrap_hide + _desk.scrap_cap_gap - WordBox.cap_drop(font, px)
	var foot: float = _desk.scrap_base_gap + edge.z - font.get_descent(px)
	return Vector4(edge.x + _desk.scrap_side, top, edge.y + _desk.scrap_side, foot)


## How tall lines of the type stand at px.
func lines_tall(lines: int, px: int) -> float:
	var gaps: float = get_theme_constant("line_spacing") * (lines - 1)
	return get_theme_font("font").get_height(px) * lines + gaps


## The room the seat keeps under the card's foot for the scrap of two lines at the most
## the words are set at, said or not.
func room_under() -> float:
	var px: int = type_size()
	var margins: Vector4 = inset(px)
	return margins.y - _desk.scrap_hide + lines_tall(LINES, px) + margins.w


## The line at the text size, smaller where it would need more lines than the room has.
func _fit(line: String) -> void:
	var font: Font = get_theme_font("font")
	var wide: float = _measure if is_finite(_measure) else maxf(size.x, 200.0)
	var fits: Callable = func(font_size: int) -> bool:
		var tall: float = (
			font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, wide, font_size).y
		)
		return font_size <= type_size() and roundi(tall / font.get_height(font_size)) <= LINES
	add_theme_font_size_override("font_size", TextSize.fit(SIZE, SIZE, fits))


## Sets the most the words are set at, never over the chosen size nor under Standard: the
## left column steps it down where the seat leaves the Campaign tray short (ADR 0034).
func fit_type(px: int) -> void:
	var most: int = clampi(px, TextSize.least(SIZE), TextSize.px(SIZE))
	if most == _most:
		return
	_most = most
	if not text.is_empty():
		_fit(text)
	room_changed.emit()


## The most the words are set at now, in pixels.
func type_size() -> int:
	return mini(_most, TextSize.px(SIZE)) if _most > 0 else TextSize.px(SIZE)


func _finish() -> void:
	visible_characters = -1
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	finished.emit()


func _on_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if skip():
			accept_event()
