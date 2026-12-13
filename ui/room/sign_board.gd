class_name SignBoard
extends Button
## Arrow-board button nailed to a signpost. It draws a plank sized to its height and its text,
## with the text carved into the wood and centred on the clear wood. While hovered or focused
## it glows (RoomGlow) and turns on its nails toward the pointer; pressing levels it and
## darkens it.

## Meta key under which the board keeps the tween that turns it.
const TURN_META: StringName = &"sign_board_turn"
## Brightness multiplier applied while the board is lit and turned.
const LIT: float = 1.14
## Offset of the carved text's shadow edge, as a fraction of the cut depth.
const NEAR: float = 0.6

## Clear wood of the plank, in the painting's pixels.
var _wood: Rect2
## Size of the painting, in its own pixels.
var _art: Vector2
## Distance of the nails from the left end, as a multiple of the board's height.
var _nail: float
## Least clear wood before and after the text, in pixels.
var _inset: Vector2
## Rotation toward the pointer, in radians.
var _turn: float
## Glow reach, as a multiple of the room's.
var _far: float
var _hovered: bool = false
## True once the board is permanently unlit.
var _out: bool = false
var _glow: RoomGlow = null
## One plank style per button state.
var _styles: Array[RoomBox] = []
## Text colour, shadow-edge colour and highlight-edge colour of the carved text.
var _inks: Array[Color] = [ScreenKit.INK, ScreenKit.INK, Color.TRANSPARENT]
## Carve depth, as a fraction of the text size.
var _deep: float = 0.0
## Text size in pixels; the button size until the page sets another.
var _px: int = TextSize.px(CommonsTheme.STYLE.button_size)


## Creates a board from plank `part_name` (one of RoomParts.PLANKS) showing `words`. `wood` is
## the clear wood in the painting's pixels, `nail` the nail distance as a multiple of the
## height, `inset` the least clear wood before and after the text, and `answer` the turn in
## degrees (x) and the glow reach as a multiple of the room's (y).
func _init(
	part_name: String, words: String, wood: Rect2, nail: float, inset: Vector2, answer: Vector2
) -> void:
	text = words
	theme_type_variation = CommonsTheme.GHOST
	_wood = wood
	_art = RoomKit.art(part_name).get_size()
	_nail = nail
	_inset = inset
	_turn = -deg_to_rad(answer.x)
	_far = answer.y
	for state: String in RoomKit.STATES:
		var box: RoomBox = RoomBox.new(part_name, RoomShadow.Kind.NONE)
		if state == "pressed" or state == "hover_pressed":
			box.ink = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
		add_theme_stylebox_override(state, box)
		_styles.append(box)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# The board draws its own text, so the button's text is made invisible.
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus"]:
		add_theme_color_override("font%s_color" % state, Color.TRANSPARENT)
	# The board turns itself, so a page's entrance only fades it.
	set_meta(UiMotion.LIFTS, true)
	_glow = RoomGlow.behind(self, _draw_shape)
	_glow.lit_by = lit
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_show_state)
	button_up.connect(_show_state)
	resized.connect(_on_resized)


## True while the pointer or focus is on the board and its light is not out.
func lit() -> bool:
	return not _out and (_hovered or has_focus())


## True while the board is lit and not pressed, so it is turned or turning toward the pointer.
func shows_turned() -> bool:
	return lit() and not is_pressed()


## Turns the board's light off permanently and levels it, for when its page is left.
func put_out() -> void:
	_out = true
	_show_state()


## Carves the text. `colours` are the text, shadow-edge and highlight-edge colours; `depth` is
## the cut depth as a fraction of the text size.
func letter(colours: Array[Color], depth: float) -> void:
	_inks = colours
	_deep = depth
	queue_redraw()


## Sets the text size from `base`, the size at the standard text setting.
func set_words_size(base: int) -> void:
	_px = TextSize.px(base)
	add_theme_font_size_override("font_size", _px)
	queue_redraw()


## The colours passed to letter(). For tests.
func inks() -> Array[Color]:
	return _inks


## Carve depth in pixels. For tests.
func deep() -> float:
	return _deep * _px


## The glow behind the board, for its page to configure and for tests.
func glow() -> RoomGlow:
	return _glow


## Board width for `board_height` that leaves the text room on the clear wood.
func width_for(board_height: float) -> float:
	var ends: Vector2 = _ends(board_height)
	return ceilf(2.0 * (ends.x + _inset.x) + _words_wide() + ends.y)


## Least board width for `board_height` that keeps the text clear of the nails and the point.
func least_width(board_height: float) -> float:
	var ends: Vector2 = _ends(board_height)
	return ceilf(ends.x + ends.y + _words_wide() + _inset.x + _inset.y)


## Distance of the nails from the left end at `board_height`; the post stands there.
func nail_at(board_height: float) -> float:
	return _nail * board_height


## Clear wood the text sits on, in the button's pixels.
func clear_wood() -> Rect2:
	return _wood_on(size)


## Box the text's ink fills as drawn, including the cut's shadow lip, in the button's pixels.
func words_ink() -> Rect2:
	var ink: Rect2 = _ink()
	return Rect2(ink.position + _words_at(), ink.size)


## Clear wood on a board of `extent`, in that board's pixels. The ends keep their size and the
## middle stretches.
func _wood_on(extent: Vector2) -> Rect2:
	var drawn: Rect2 = _styles[0].drawn_rect(Rect2(Vector2.ZERO, extent))
	var zoom: float = drawn.size.y / _art.y
	var wood: Rect2 = Rect2(drawn.position + _wood.position * zoom, Vector2.ZERO)
	wood.end = Vector2(
		drawn.end.x - (_art.x - _wood.end.x) * zoom, drawn.position.y + _wood.end.y * zoom
	)
	return wood


## Lengths of the nailed end and of the point at `board_height`.
func _ends(board_height: float) -> Vector2:
	var wood: Rect2 = _wood_on(Vector2(board_height, board_height))
	return Vector2(wood.position.x, board_height - wood.end.x)


func _words_wide() -> float:
	return get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x


## Start of the text line on its baseline, in whole pixels, that centres the ink on the clear
## wood.
func _words_at() -> Vector2:
	return (clear_wood().get_center() - _ink().get_center()).round()


## Box the ink fills when the line starts at the origin of its baseline, including the
## shadow lip on the upper left.
func _ink() -> Rect2:
	var line: TextLine = TextLine.new()
	line.add_string(text, get_theme_font("font"), _px)
	var lip: float = deep() * NEAR
	return TypeInk.box(line.get_rid()).grow_individual(lip, lip, 0.0, 0.0)


# The pivot sits on the nails so the board swings on them.
func _on_resized() -> void:
	pivot_offset_ratio = Vector2(nail_at(size.y) / maxf(size.x, 1.0), 0.5)


func _on_hover(is_on: bool) -> void:
	_hovered = is_on
	if is_on and not _out:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


## Lights and turns the board toward the pointer, or levels and unlights it, overshooting like
## a board on two nails.
func _show_state() -> void:
	var turned: bool = shows_turned()
	var target_rotation: float = _turn if turned else 0.0
	z_index = ScreenKit.LAYER_LIFTED if lit() else 0
	# Self modulate tints the board and its text but not the glow behind it.
	self_modulate = Color(LIT, LIT, LIT) if turned else Color.WHITE
	_glow.queue_redraw()
	if UiMotion.reduced():
		rotation = target_rotation
		return
	var tween: Tween = UiMotion.hold(self, TURN_META, create_tween())
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation", target_rotation, RoomKit.ROOM.swing_time / 2.0)


func _draw() -> void:
	var font: Font = get_theme_font("font")
	var origin: Vector2 = _words_at()
	var lip: float = deep()
	# Highlight edge first, then shadow edge, then the text over both.
	_say(font, origin + Vector2(lip, lip), _inks[2])
	_say(font, origin - Vector2(lip, lip) * NEAR, _inks[1])
	_say(font, origin, _inks[0])


func _say(font: Font, origin: Vector2, ink: Color) -> void:
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _px, ink)


## Draws the plank's shape moved by `offset`, for the glow.
func _draw_shape(canvas_item: RID, offset: Vector2, strength: Color) -> void:
	_styles[0].draw_shape(canvas_item, Rect2(offset * _far, size), strength)
