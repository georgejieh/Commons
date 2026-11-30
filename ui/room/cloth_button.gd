class_name ClothButton
extends Button
## A control that is a cloth painted in the page's own picture (ADR 0044): its words are
## lettered on it, leaning as it hangs. While the pointer or the focus is on it, it is lit:
## a soft glow stands behind it in its own shape (RoomGlow), fading out toward each hand
## that holds it so no light lies over a fist, and the cloth swells toward the hand as a
## breath of wind fills it and catches the light. Pressed, it falls slack and darkens. It
## is the painting's own pixels drawn again inside the cloth's outline, so at rest nothing
## shows, and it takes a press only on the cloth. Under reduced motion the state changes at
## once.

## Where the button keeps the tween that swells it.
const SWELL_META: StringName = &"cloth_button_swell"
## How much lighter the swollen cloth is, as it catches the light.
const LIT: float = 0.12

var _hovered: bool = false
## How far the cloth is swollen, from 0 to 1.
var _swell: float = 0.0
## The cloth is drawn here, behind the words and upright while the words lean.
var _behind: Control = Control.new()
var _art: Texture2D = null
## The cloth's outline, in pixels from this button's corner while it is upright.
var _outline: PackedVector2Array = []
## Where each point of the outline lies on the painting, as shares of it.
var _shares: PackedVector2Array = []
## How far each point of the outline goes at the full swell.
var _reach: PackedVector2Array = []
## How free of a holding hand each point of the outline is, from 0 at a fist to 1: how
## much of the glow shows there.
var _free: PackedFloat32Array = []
## How far the glow reaches, as a multiple of the room's, and how strong it is, as a share
## of the room's.
var _far: float
var _strong: float
## True once its light is put out for good.
var _out: bool = false
var _glow: RoomGlow = null
## The words keep to the cloth's calm: one box for every state.
var _margins: StyleBoxEmpty = StyleBoxEmpty.new()


## A cloth lettered with words at a Standard size, which the text size sets (ADR 0034).
## light is how far its glow reaches and how strong it is, each as a multiple of the room's.
func _init(words: String, base_size: int, light: Vector2 = Vector2.ONE) -> void:
	_far = light.x
	_strong = light.y
	text = words
	theme_type_variation = CommonsTheme.PRIMARY
	add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	add_theme_font_size_override("font_size", TextSize.px(base_size))
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, _margins)
	RoomKit.dark_words(self)
	# Its scale is its own answer's, so a page's entrance only fades it.
	set_meta(UiMotion.LIFTS, true)
	_behind.show_behind_parent = true
	_behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_behind.draw.connect(_draw_cloth)
	add_child(_behind)
	_glow = RoomGlow.behind(self, _draw_shape)
	_glow.lit_by = lit
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_show_state)
	button_up.connect(_show_state)


## Hangs the button on a cloth of a painting: its outline in the parent's pixels and as
## shares of the painting, how far each point of it goes at the full swell, how free of a
## holding hand each point is (0 at a fist, 1 clear of every hand), the middle of the calm
## its words stand in, and how far the cloth leans, in degrees.
func hang(
	painting: Texture2D,
	outline: PackedVector2Array,
	shares: PackedVector2Array,
	reach: PackedVector2Array,
	free: PackedFloat32Array,
	middle: Vector2,
	lean: float
) -> void:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	_art = painting
	_shares = shares
	_reach = reach
	_free = free
	_outline = outline.duplicate()
	for index: int in _outline.size():
		_outline[index] -= box.position
	position = box.position
	size = box.size
	# The words lean about their own middle, and the cloth behind them stays upright.
	var calm: Vector2 = middle - box.position
	pivot_offset = calm
	rotation_degrees = lean
	_behind.position = Vector2.ZERO
	_behind.size = box.size
	_behind.pivot_offset = calm
	_behind.rotation_degrees = -lean
	begin_bulk_theme_override()
	_margins.content_margin_left = maxf(2.0 * calm.x - box.size.x, 0.0)
	_margins.content_margin_right = maxf(box.size.x - 2.0 * calm.x, 0.0)
	_margins.content_margin_top = maxf(2.0 * calm.y - box.size.y, 0.0)
	_margins.content_margin_bottom = maxf(box.size.y - 2.0 * calm.y, 0.0)
	end_bulk_theme_override()
	_behind.queue_redraw()


## True while the cloth is lit: the pointer or the focus is on it, and its light is not out.
func lit() -> bool:
	return not _out and (_hovered or has_focus())


## True while the cloth shows its swollen state, or is on its way to it: lit, and not held
## down.
func shows_swollen() -> bool:
	return lit() and not is_pressed()


## Puts the cloth's light out for good and lets it fall slack, as when its page is left.
func put_out() -> void:
	_out = true
	_show_state()


## The glow behind the cloth, for its page to set its light and for tests.
func glow() -> RoomGlow:
	return _glow


## How much of the glow shows at each point of the outline, from 0 at a fist to 1. For
## tests.
func free_of_hands() -> PackedFloat32Array:
	return _free


## How far the cloth is swollen, from 0 to 1, for tests.
func swollen() -> float:
	return _swell


## The cloth's outline as it is drawn now, on the screen, for tests.
func outline_on_screen() -> PackedVector2Array:
	return _behind.get_global_transform() * _drawn()


# A press counts on the cloth, not in the corners of its box.
func _has_point(point: Vector2) -> bool:
	var upright: Vector2 = _behind.get_transform().affine_inverse() * point
	return Geometry2D.is_point_in_polygon(upright, _outline)


func _on_hover(on: bool) -> void:
	_hovered = on
	if on and not _out:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _show_state() -> void:
	var to: float = 1.0 if shows_swollen() else 0.0
	_behind.queue_redraw()
	_glow.queue_redraw()
	if UiMotion.reduced():
		_set_swell(to)
		return
	var tween: Tween = UiMotion.hold(self, SWELL_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_swell, _swell, to, RoomKit.ROOM.open_time)


func _set_swell(share: float) -> void:
	_swell = share
	_behind.queue_redraw()
	_glow.queue_redraw()


## The outline as far swollen as the cloth is.
func _drawn() -> PackedVector2Array:
	var drawn: PackedVector2Array = _outline.duplicate()
	for index: int in drawn.size():
		drawn[index] += _reach[index] * _swell
	return drawn


func _draw_cloth() -> void:
	if _outline.is_empty():
		return
	var drawn: PackedVector2Array = _drawn()
	var light: float = 1.0 + LIT * _swell
	var ink: Color = Color(light, light, light)
	if is_pressed():
		ink = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
	_behind.draw_colored_polygon(drawn, ink, _shares, _art)


## The cloth in its own shape as it is swollen now, moved by offset, for its glow: whole
## where the cloth is free and nothing at a hand that holds it. The glow is this button's,
## which leans with the words, so the shape is drawn upright as the cloth is.
func _draw_shape(to: RID, offset: Vector2, strength: Color) -> void:
	if _outline.is_empty():
		return
	var drawn: PackedVector2Array = _drawn()
	var shows: PackedColorArray = []
	shows.resize(drawn.size())
	for index: int in drawn.size():
		drawn[index] += offset * _far
		shows[index] = Color(strength, strength.a * _strong * _free[index])
	RenderingServer.canvas_item_add_set_transform(to, _behind.get_transform())
	RenderingServer.canvas_item_add_polygon(to, drawn, shows)
	RenderingServer.canvas_item_add_set_transform(to, Transform2D.IDENTITY)
