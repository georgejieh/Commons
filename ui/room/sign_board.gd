class_name SignBoard
extends Button
## A control that is an arrow board nailed to a signpost (ADR 0044): a painted plank drawn
## to the height it is given and as long as its words need, its nails and its point at
## their own size. Its words sit true on its clear wood, the wood its painting shows
## between its nails and where its point begins: the middle of their ink is the middle of
## that wood, across and up and down, and they turn with the board. The words are in the
## wood (ADR 0045): the board draws them itself over its plank, cut into it, with a
## shadowed wall on the upper left of every stroke and a lit one on the lower right. They
## are the button's own string at its own size, nearly solid through a stroke, so they
## read first. While the pointer or the focus is on
## it, it is lit: a soft glow stands behind it in its own shape (RoomGlow), it catches the
## light, and it stays turned on its nails toward the hand, its point lifted, over the
## boards beside it. Pressed, it is pushed back level and darkens. Under reduced motion it
## turns at once.

## Where the board keeps the tween that turns it.
const TURN_META: StringName = &"sign_board_turn"
## How much lighter the lit board is, turned to the light.
const LIT: float = 1.14
## How far a cut's shadowed wall stands out from a stroke, as a share of its depth.
const NEAR: float = 0.6

## The plank's clear wood in its painting's pixels: across, from its nails to where its
## point begins, and down, the wood's own rows.
var _wood: Rect2
## The painting's size, in its own pixels.
var _art: Vector2
## How far along the board its nails are, as a multiple of its height.
var _nail: float
## The least clear wood before the board's words and after them, in pixels.
var _inset: Vector2
## How far it turns toward the hand, in radians: its point lifts.
var _turn: float
## How far its glow reaches, as a multiple of the room's.
var _far: float
var _hovered: bool = false
## True once its light is put out for good.
var _out: bool = false
var _glow: RoomGlow = null
## The plank in every state.
var _styles: Array[RoomBox] = []
## The words' own colour through a stroke, the colour of the cut's shadowed wall and the
## light its far wall catches.
var _inks: Array[Color] = [ScreenKit.INK, ScreenKit.INK, Color.TRANSPARENT]
## How deep the cut is, as a share of the type's size.
var _deep: float = 0.0
## The size its words are drawn at: the game's buttons', until its page gives another.
var _px: int = TextSize.px(CommonsTheme.STYLE.button_size)


## A board cut from part_name, one of RoomParts.PLANKS, that says words. wood is the
## plank's clear wood in its painting's pixels, from its nails to where its point begins
## and over its wood's own rows; nail is how far along it its nails are, as a multiple of
## its height; inset is the least clear wood before the words and after them; answer is
## how far it turns toward the hand, in degrees, and how far its glow reaches, as a
## multiple of the room's.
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
	# The board draws its words itself, so the button's own are never seen.
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus"]:
		add_theme_color_override("font%s_color" % state, Color.TRANSPARENT)
	# Its turn is its own answer's, so a page's entrance only fades it.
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


## True while the board is lit: the pointer or the focus is on it, and its light is not out.
func lit() -> bool:
	return not _out and (_hovered or has_focus())


## True while the board is turned toward the hand, or is on its way there: lit, and not
## held down.
func shows_turned() -> bool:
	return lit() and not is_pressed()


## Puts the board's light out for good and lets it hang level, as when its page is left.
func put_out() -> void:
	_out = true
	_show_state()


## Has the words cut into the wood. colours are the words' own colour, the colour of the
## cut's shadowed wall and the light its far wall catches; depth is how deep the cut is,
## as a share of the type's size.
func letter(colours: Array[Color], depth: float) -> void:
	_inks = colours
	_deep = depth
	queue_redraw()


## Sets the board's words at a size, given as it is at Standard (ADR 0034).
func set_words_size(base: int) -> void:
	_px = TextSize.px(base)
	add_theme_font_size_override("font_size", _px)
	queue_redraw()


## The words' inks, as letter() takes them. For tests.
func inks() -> Array[Color]:
	return _inks


## How deep the cut is, in pixels. For tests.
func deep() -> float:
	return _deep * _px


## The glow behind the board, for its page to set its light and for tests.
func glow() -> RoomGlow:
	return _glow


## How wide the board is at a height when its words have room on it: its clear wood
## longer than they are by its nailed end and twice its inset.
func width_for(tall: float) -> float:
	var ends: Vector2 = _ends(tall)
	return ceilf(2.0 * (ends.x + _inset.x) + _words_wide() + ends.y)


## The least width at a height that holds its words clear of its nails and its point.
func least_width(tall: float) -> float:
	var ends: Vector2 = _ends(tall)
	return ceilf(ends.x + ends.y + _words_wide() + _inset.x + _inset.y)


## How far along the board its nails are at a height: where its post stands behind it.
func nail_at(tall: float) -> float:
	return _nail * tall


## The clear wood the words sit on, in this button's own pixels: across, from its nails
## to where its point begins, and down, the wood's own rows, as its painting has them.
func clear_wood() -> Rect2:
	return _wood_on(size)


## The box the words' ink fills as they are drawn, the lip of their cut counted, in this
## button's own pixels.
func words_ink() -> Rect2:
	var ink: Rect2 = _ink()
	return Rect2(ink.position + _words_at(), ink.size)


## The plank's clear wood on a board of a size, in that board's pixels: the painting's
## ends keep their own size and its middle is as long as the board needs.
func _wood_on(extent: Vector2) -> Rect2:
	var drawn: Rect2 = _styles[0].drawn_rect(Rect2(Vector2.ZERO, extent))
	var zoom: float = drawn.size.y / _art.y
	var wood: Rect2 = Rect2(drawn.position + _wood.position * zoom, Vector2.ZERO)
	wood.end = Vector2(
		drawn.end.x - (_art.x - _wood.end.x) * zoom, drawn.position.y + _wood.end.y * zoom
	)
	return wood


## How long the board's nailed end is at a height, and how long its point.
func _ends(tall: float) -> Vector2:
	var wood: Rect2 = _wood_on(Vector2(tall, tall))
	return Vector2(wood.position.x, tall - wood.end.x)


func _words_wide() -> float:
	return get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x


## Where the words' line starts on its baseline, on whole pixels: where the middle of
## their ink is the middle of the clear wood.
func _words_at() -> Vector2:
	return (clear_wood().get_center() - _ink().get_center()).round()


## The box the words' ink fills when their line starts at the origin of its baseline:
## every letter's own box, and the cut's shadowed lip on their upper left. A line of type
## holds more under its letters than over them, so the line's own box would set them low.
func _ink() -> Rect2:
	var server: TextServer = TextServerManager.get_primary_interface()
	var line: TextLine = TextLine.new()
	line.add_string(text, get_theme_font("font"), _px)
	var ink: Rect2 = Rect2()
	var pen: float = 0.0
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		var face: RID = glyph["font_rid"]
		var at_size: Vector2i = Vector2i(int(glyph["font_size"]), 0)
		var index: int = glyph["index"]
		var offset: Vector2 = glyph["offset"]
		var extent: Vector2 = server.font_get_glyph_size(face, at_size, index)
		if extent.x > 0.0 and extent.y > 0.0:
			var from: Vector2 = server.font_get_glyph_offset(face, at_size, index)
			var box: Rect2 = Rect2(Vector2(pen, 0.0) + offset + from, extent)
			ink = box if ink.size == Vector2.ZERO else ink.merge(box)
		pen += float(glyph["advance"])
	var lip: float = deep() * NEAR
	return ink.grow_individual(lip, lip, 0.0, 0.0)


# The nails the board swings on keep to its size.
func _on_resized() -> void:
	pivot_offset_ratio = Vector2(nail_at(size.y) / maxf(size.x, 1.0), 0.5)


func _on_hover(on: bool) -> void:
	_hovered = on
	if on and not _out:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


## Lights the board and turns it toward the hand, or lets it hang level and unlit, past
## its place and back as a board on two nails goes.
func _show_state() -> void:
	var turned: bool = shows_turned()
	var to: float = _turn if turned else 0.0
	z_index = ScreenKit.LAYER_LIFTED if lit() else 0
	# The board and its words, and not the glow behind them.
	self_modulate = Color(LIT, LIT, LIT) if turned else Color.WHITE
	_glow.queue_redraw()
	if UiMotion.reduced():
		rotation = to
		return
	var tween: Tween = UiMotion.hold(self, TURN_META, create_tween())
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation", to, RoomKit.ROOM.swing_time / 2.0)


func _draw() -> void:
	var font: Font = get_theme_font("font")
	var at: Vector2 = _words_at()
	var by: float = deep()
	# The far wall's light first, then the near wall's shadow, each a lip of the cut.
	_say(font, at + Vector2(by, by), _inks[2])
	_say(font, at - Vector2(by, by) * NEAR, _inks[1])
	_say(font, at, _inks[0])


func _say(font: Font, at: Vector2, ink: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _px, ink)


## The plank in its own shape, moved by offset, for its glow.
func _draw_shape(to: RID, offset: Vector2, strength: Color) -> void:
	_styles[0].draw_shape(to, Rect2(offset * _far, size), strength)
