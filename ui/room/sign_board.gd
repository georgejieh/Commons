class_name SignBoard
extends Button
## A control that is an arrow board nailed to a signpost (ADR 0044): a painted plank drawn
## to the height it is given and as long as its words need, its nails and its point at
## their own size. Its words stand on the middle of its body, between its blunt end and
## where its point begins, and never over its nails; the boards of one post share one
## column, which their post gives them. The words are in the wood (ADR 0045): the board
## draws them itself over its plank, cut into it, with a shadowed wall on the upper left
## of every stroke and a lit one on the lower right, or burned into it, with a singe round
## every stroke. They are the button's own string at its own size, nearly solid through a
## stroke, so they read first. While the pointer or the focus is on
## it, it is lit: a soft glow stands behind it in its own shape (RoomGlow), it catches the
## light, and it stays turned on its nails toward the hand, its point lifted, over the
## boards beside it. Pressed, it is pushed back level and darkens. Under reduced motion it
## turns at once.

## Where the board keeps the tween that turns it.
const TURN_META: StringName = &"sign_board_turn"
## How much lighter the lit board is, turned to the light.
const LIT: float = 1.14

## The plank's sprite: how far along it its nails are, where its clear wood starts and how
## long its point is, each as a multiple of its height.
var _nail: float
var _blunt: float
var _point: float
## The clear wood before the board's words and after them, in pixels.
var _inset: Vector2
## How far over the board's middle its words stand, as a multiple of its height.
var _rise: float
## How far it turns toward the hand, in radians: its point lifts.
var _turn: float
## How far its glow reaches, as a multiple of the room's.
var _far: float
## Where its post has the middle of its words stand along it, in pixels; under 0, where
## the board itself would.
var _column: float = -1.0
var _hovered: bool = false
## True once its light is put out for good.
var _out: bool = false
var _glow: RoomGlow = null
## The words keep to the clear wood: one box for every state.
var _styles: Array[RoomBox] = []
## Whether the words are cut into the wood, or burned into it.
var _carved: bool = true
## The words' own colour through a stroke, the colour of a cut's shadowed wall or of a
## burn's singe, and the light a cut's far wall catches.
var _inks: Array[Color] = [ScreenKit.INK, ScreenKit.INK, Color.TRANSPARENT]
## How deep the cut is or how far the singe spreads, as a share of the type's size.
var _deep: float = 0.0
## The size its words are drawn at: the game's buttons', until its page gives another.
var _px: int = TextSize.px(CommonsTheme.STYLE.button_size)


## A board cut from part_name, one of RoomParts.PLANKS, that says words. shape is the
## plank's nails, clear wood and point and how far over its middle its words stand, as
## multiples of its height; inset is the clear wood before the words and after them;
## answer is how far it turns toward the hand, in degrees, and how far its glow reaches,
## as a multiple of the room's.
func _init(
	part_name: String, words: String, shape: Vector4, inset: Vector2, answer: Vector2
) -> void:
	text = words
	theme_type_variation = CommonsTheme.GHOST
	_nail = shape.x
	_blunt = shape.y
	_point = shape.z
	_rise = shape.w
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


## Has the words cut into the wood (cut) or burned into it. colours are the words' own
## colour, the colour of a cut's shadowed wall or of a burn's singe, and the light a
## cut's far wall catches; depth is how deep the cut is or how far the singe spreads, as
## a share of the type's size.
func letter(cut: bool, colours: Array[Color], depth: float) -> void:
	_carved = cut
	_inks = colours
	_deep = depth
	queue_redraw()


## Sets the board's words at a size, given as it is at Standard (ADR 0034).
func set_words_size(base: int) -> void:
	_px = TextSize.px(base)
	add_theme_font_size_override("font_size", _px)
	queue_redraw()


## Whether the words are cut into the wood, or burned into it. For tests.
func carved() -> bool:
	return _carved


## The words' inks, as letter() takes them. For tests.
func inks() -> Array[Color]:
	return _inks


## How deep the cut is or how far the singe spreads, in pixels. For tests.
func deep() -> float:
	return _deep * _px


## The glow behind the board, for its page to set its light and for tests.
func glow() -> RoomGlow:
	return _glow


## How wide the board is at a height when its words stand on the middle of its body: as
## much clear wood after them as their start keeps from the blunt end.
func width_for(tall: float) -> float:
	return ceilf(2.0 * (_blunt * tall + _inset.x) + _words_wide() + _point * tall)


## The least width at a height that holds its words clear of its nails and its point.
func least_width(tall: float) -> float:
	return ceilf((_blunt + _point) * tall + _words_wide() + _inset.x + _inset.y)


## Where the middle of its words would stand along the board by itself, in pixels: the
## middle of its body, or as near that as keeps the words' start off the nails.
func own_column() -> float:
	var body: float = size.x - _point * size.y
	return maxf(body / 2.0, _blunt * size.y + _inset.x + _words_wide() / 2.0)


## Has the middle of its words stand at a place along the board, in pixels, for a post
## whose boards share one column; under 0, where the board itself would.
func set_column(at: float) -> void:
	_column = at
	_on_resized()


## How far along the board its nails are at a height: where its post stands behind it.
func nail_at(tall: float) -> float:
	return _nail * tall


## The clear wood the words may stand in, in this button's own pixels: from clear of its
## nails to where its point begins. For tests.
func clear_wood() -> Rect2:
	var left: float = _blunt * size.y
	return Rect2(left, 0.0, size.x - _point * size.y - left, size.y)


## Where the words stand across the board, in this button's own pixels: their left end
## and their right. For tests.
func words_span() -> Vector2:
	var wide: float = _words_wide()
	var middle: float = _words_middle()
	return Vector2(middle - wide / 2.0, middle + wide / 2.0)


func _words_wide() -> float:
	var font: Font = get_theme_font("font")
	var px: int = get_theme_font_size("font_size")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## The middle of the words: where the post has it, and never nearer the nails than the
## words' start may come.
func _words_middle() -> float:
	return maxf(own_column(), _column)


# The words' room and the nails the board swings on keep to its size.
func _on_resized() -> void:
	var body: float = size.x - _point * size.y
	var wide: float = _words_wide()
	# Never more than leaves the words their room, or the margins would outgrow the board
	# and resize it again without end.
	var lead: float = clampf(2.0 * _words_middle() - body, 0.0, maxf(body - wide, 0.0))
	begin_bulk_theme_override()
	for box: RoomBox in _styles:
		# The button sets its words on the middle of what its margins leave.
		box.content_margin_left = lead
		box.content_margin_right = size.x - body
		# A line of type holds more under its letters than over them: lifted, its
		# capitals stand in the middle of the wood.
		box.content_margin_bottom = 2.0 * _rise * size.y
	end_bulk_theme_override()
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
	# Where the button would set its own words: on the middle of what its margins leave.
	var box: StyleBox = _styles[0]
	var room: float = size.y - box.get_margin(SIDE_TOP) - box.get_margin(SIDE_BOTTOM)
	var top: float = box.get_margin(SIDE_TOP) + (room - font.get_height(_px)) / 2.0
	var at: Vector2 = Vector2(words_span().x, top + font.get_ascent(_px))
	var by: float = deep()
	if _carved:
		# The far wall's light first, then the near wall's shadow, each a lip of the cut.
		_say(font, at + Vector2(by, by), _inks[2])
		_say(font, at - Vector2(by, by) * 0.6, _inks[1])
	else:
		# An outline shows a quarter of its size at each side of a stroke.
		var faint: Color = Color(_inks[1], _inks[1].a * 0.5)
		draw_string_outline(
			font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _px, roundi(by * 4.0), faint
		)
		draw_string_outline(
			font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _px, roundi(by * 2.0), _inks[1]
		)
	_say(font, at, _inks[0])


func _say(font: Font, at: Vector2, ink: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _px, ink)


## The plank in its own shape, moved by offset, for its glow.
func _draw_shape(to: RID, offset: Vector2, strength: Color) -> void:
	_styles[0].draw_shape(to, Rect2(offset * _far, size), strength)
