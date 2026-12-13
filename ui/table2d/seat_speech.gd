class_name SeatSpeech
extends Label
## A villager's last words, shown on a scrap under the card. A line types out in step with
## the villager's voice, and a click shows the rest. Room for two lines is always reserved so
## the card height never changes; a longer line is set smaller, down to Standard size.

## Emitted when the player skips the line typing out, so its voice should stop.
signal skipped
## Emitted when the line typing out finishes or is skipped.
signal finished
## Emitted when the room reserved for the scrap changes because the maximum text size did.
signal room_changed

## Font size of the line at Standard text size.
const SIZE: int = 20
## Number of lines the reserved room holds; longer text is set smaller.
const LINES: int = 2

## Maximum font size in pixels; 0 means the chosen text size.
var _most: int = 0
## Time at which each character of the current line appears, and the time typed so far.
var _reveal: PackedFloat32Array = PackedFloat32Array()
var _typed: float = 0.0
## Maximum text width before wrapping: the card width less the scrap's margins.
var _measure: float = INF
var _desk: DeskTop = TableDesk.DESK


func _init() -> void:
	add_theme_font_size_override("font_size", TextSize.px(SIZE))
	add_theme_color_override("font_color", ScreenKit.INK)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	max_lines_visible = LINES
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	# Only a line still typing takes a click (to finish it); otherwise clicks pass through
	# to whatever is under the scrap.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gui_input.connect(_on_input)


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


## Shows `line`. With `reveal` times it types out one character at each time; without, it
## shows at once.
func say(line: String, reveal: PackedFloat32Array = PackedFloat32Array()) -> void:
	text = line
	_fit(line)
	_reveal = reveal
	_typed = 0.0
	visible_characters = -1 if reveal.is_empty() else 0
	set_process(not reveal.is_empty())
	mouse_filter = Control.MOUSE_FILTER_IGNORE if reveal.is_empty() else Control.MOUSE_FILTER_STOP


## Shows the rest of a line still typing out. Returns true if one was.
func skip() -> bool:
	if not is_typing():
		return false
	_finish()
	skipped.emit()
	return true


## Returns true while a line is typing out.
func is_typing() -> bool:
	return is_processing()


## Returns the number of characters of the current line shown so far.
func shown_characters() -> int:
	return text.length() if visible_characters < 0 else visible_characters


## Returns the scrap's rect in the seat's pixels, for a card `card_width` wide whose foot is
## at `card_foot`. The width fits the words plus margins, between scrap_least and the card
## width less scrap_from on each side; the height fits the lines; the top is scrap_hide
## above the card's foot.
func scrap_rect(card_width: float, card_foot: float) -> Rect2:
	var max_width: float = card_width - _desk.scrap_from * 2.0
	var px: int = get_theme_font_size("font_size")
	var margins: Vector4 = inset(px)
	if not is_equal_approx(_measure, max_width - margins.x - margins.z):
		_measure = max_width - margins.x - margins.z
		_fit(text)
		px = get_theme_font_size("font_size")
		margins = inset(px)
	var font: Font = get_theme_font("font")
	var text_block: Vector2 = font.get_multiline_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, _measure, px
	)
	var scrap_width: float = ceilf(text_block.x) + 2.0 + margins.x + margins.z
	scrap_width = clampf(scrap_width, _desk.scrap_least, max_width)
	var lines: int = clampi(roundi(text_block.y / font.get_height(px)), 1, LINES)
	var scrap_height: float = margins.y + lines_tall(lines, px) + margins.w
	return Rect2(_desk.scrap_from, card_foot - _desk.scrap_hide, scrap_width, scrap_height)


## Applies the scrap's margins around the current text and returns its rect, as scrap_rect().
func lay(card_width: float, card_foot: float) -> Rect2:
	var rect: Rect2 = scrap_rect(card_width, card_foot)
	var paper: StyleBox = (get_parent() as Control).get_theme_stylebox("panel")
	var margins: Vector4 = inset(get_theme_font_size("font_size"))
	for side: int in 4:
		paper.set_content_margin(side as Side, margins[side])
	return rect


## Returns the scrap's margins around the text at `px` as (left, top, right, bottom). The top
## puts the first line's capitals scrap_cap_gap below the card's foot; the bottom puts the
## last baseline scrap_base_gap above the torn edge.
func inset(px: int) -> Vector4:
	var font: Font = get_theme_font("font")
	var edge: Vector3 = _desk.scrap_edge
	var top: float = _desk.scrap_hide + _desk.scrap_cap_gap - WordBox.cap_drop(font, px)
	var foot: float = _desk.scrap_base_gap + edge.z - font.get_descent(px)
	return Vector4(edge.x + _desk.scrap_side, top, edge.y + _desk.scrap_side, foot)


## Returns the height of `lines` lines of text at `px`.
func lines_tall(lines: int, px: int) -> float:
	var gaps: float = get_theme_constant("line_spacing") * (lines - 1)
	return get_theme_font("font").get_height(px) * lines + gaps


## Returns the room reserved under the card for a two-line scrap at the maximum text size,
## whether or not a line is shown.
func room_under() -> float:
	var px: int = type_size()
	var margins: Vector4 = inset(px)
	return margins.y - _desk.scrap_hide + lines_tall(LINES, px) + margins.w


## Sets the font size for `line`, smaller if it would need more lines than LINES.
func _fit(line: String) -> void:
	var font: Font = get_theme_font("font")
	var wrap_width: float = _measure if is_finite(_measure) else maxf(size.x, 200.0)
	var fits: Callable = func(font_size: int) -> bool:
		var text_height: float = (
			font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, wrap_width, font_size).y
		)
		return (
			font_size <= type_size() and roundi(text_height / font.get_height(font_size)) <= LINES
		)
	add_theme_font_size_override("font_size", TextSize.fit(SIZE, SIZE, fits))


## Sets the maximum font size to `px`, clamped between Standard and the chosen size.
func fit_type(px: int) -> void:
	var limit: int = clampi(px, TextSize.least(SIZE), TextSize.px(SIZE))
	if limit == _most:
		return
	_most = limit
	if not text.is_empty():
		_fit(text)
	room_changed.emit()


## Returns the maximum font size in pixels.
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
