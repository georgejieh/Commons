class_name SignBoard
extends Button
## A control that is an arrow board nailed to a signpost (ADR 0044): a painted plank drawn
## to the height it is given and as long as its words need, its nails and its point at
## their own size. Its words stand in the clear wood between the nails and the point. While
## the pointer or the focus is on it, it stays turned on its nails toward the hand, its point
## lifted, over the boards beside it; under the pointer it catches the light too. It darkens
## while pressed, and the focus inks a gold edge round its own arrow shape. Under reduced
## motion it turns at once.

## Where the board keeps the tween that turns it.
const TURN_META: StringName = &"sign_board_turn"
## How much lighter the board is under the pointer, turned to the light.
const LIT: float = 1.1

## The plank's sprite: how far along it its nails are, where its clear wood starts and how
## long its point is, each as a multiple of its height, and the clear wood at each end of
## its words, in pixels.
var _nail: float
var _blunt: float
var _point: float
var _inset: float
## How far over the board's middle its words stand, as a multiple of its height.
var _rise: float
## How far it turns toward the hand, in radians: its point lifts.
var _turn: float
var _hovered: bool = false
## The words keep to the clear wood: one box for every state.
var _styles: Array[RoomBox] = []


## A board cut from part_name, one of RoomParts.PLANKS, that says words. shape is the
## plank's nails, clear wood and point and how far over its middle its words stand, as
## multiples of its height; inset is the clear wood at each end of the words; turn is how
## far it turns toward the hand, in degrees.
func _init(part_name: String, words: String, shape: Vector4, inset: float, turn: float) -> void:
	text = words
	theme_type_variation = CommonsTheme.GHOST
	_nail = shape.x
	_blunt = shape.y
	_point = shape.z
	_rise = shape.w
	_inset = inset
	_turn = -deg_to_rad(turn)
	for state: String in RoomKit.STATES:
		var box: RoomBox = RoomBox.new(part_name, RoomShadow.Kind.NONE)
		if state == "pressed" or state == "hover_pressed":
			box.ink = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
		elif state == "hover":
			box.ink = Color(LIT, LIT, LIT)
		add_theme_stylebox_override(state, box)
		_styles.append(box)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	RoomKit.dark_words(self)
	# Its turn is its own answer's, so a page's entrance only fades it.
	set_meta(UiMotion.LIFTS, true)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	resized.connect(_on_resized)


## True while the board is turned toward the hand, or is on its way there.
func shows_turned() -> bool:
	return _hovered or has_focus()


## How wide the board must be at a height for its words.
func width_for(tall: float) -> float:
	var font: Font = get_theme_font("font")
	var px: int = get_theme_font_size("font_size")
	var words: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return ceilf((_blunt + _point) * tall + words + 2.0 * _inset)


## How far along the board its nails are at a height: where its post stands behind it.
func nail_at(tall: float) -> float:
	return _nail * tall


## The clear wood the words stand in, in this button's own pixels, for tests.
func clear_wood() -> Rect2:
	var left: float = _blunt * size.y
	return Rect2(left, 0.0, size.x - _point * size.y - left, size.y)


## The board's own arrow shape, as shares of its box.
func outline() -> PackedVector2Array:
	var base: float = 1.0 - _point * size.y / maxf(size.x, 1.0)
	return [Vector2.ZERO, Vector2(base, 0.0), Vector2(1.0, 0.5), Vector2(base, 1.0), Vector2.DOWN]


# The words' room and the nails the board swings on keep to its size.
func _on_resized() -> void:
	begin_bulk_theme_override()
	for box: RoomBox in _styles:
		box.content_margin_left = _blunt * size.y + _inset
		box.content_margin_right = _point * size.y + _inset
		# A line of type holds more under its letters than over them: lifted, its
		# capitals stand in the middle of the wood.
		box.content_margin_bottom = 2.0 * _rise * size.y
	end_bulk_theme_override()
	pivot_offset_ratio = Vector2(nail_at(size.y) / maxf(size.x, 1.0), 0.5)


func _on_hover(on: bool) -> void:
	_hovered = on
	if on:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


## Turns the board toward the hand or lets it hang level, past its place and back as a
## board on two nails goes.
func _show_state() -> void:
	var turned: bool = shows_turned()
	var to: float = _turn if turned else 0.0
	z_index = ScreenKit.LAYER_LIFTED if turned else 0
	if UiMotion.reduced():
		rotation = to
		return
	var tween: Tween = UiMotion.hold(self, TURN_META, create_tween())
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation", to, RoomKit.ROOM.swing_time / 2.0)


func _draw() -> void:
	if has_focus():
		RoomEdge.trace(get_canvas_item(), Rect2(Vector2.ZERO, size), outline(), true)
