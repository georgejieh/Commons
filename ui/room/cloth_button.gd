class_name ClothButton
extends Button
## A control that is a cloth painted in the page's own picture (ADR 0045). At rest it is
## the painting itself. While the pointer or the focus is on it, it is lit: the cloth's
## lit picture, painted for it at every stage the painting has, is laid over the cloth, as
## the store's curtain shows its open one. Held down, that picture darkens, as a pressed
## board does. Nothing is tinted, stretched or glowed over the painting.
## Its words are part of the cloth and not laid over it: lettering brushed on the cloth by
## the painting's own hand, kept as ink alone and laid over the cloth in every state. Lit,
## the cloth behind the lettering is busier, so its ink is drawn darker and laid a second
## time, and the words hold. The button's own text is not drawn; it names the control for
## the focus and for a screen reader. It takes a press only on the cloth. The lit picture
## comes in over a moment; under reduced motion at once.

## Where the button keeps the tween that brings its lit picture in.
const LIT_META: StringName = &"cloth_button_lit"

var _hovered: bool = false
## How much of the lit picture shows, from 0 to 1.
var _shown: float = 0.0
## The lit picture is drawn here, under the lettering.
var _behind: Control = Control.new()
var _lit_art: Texture2D = null
## The lettering is drawn here, over the lit picture.
var _inked: Control = Control.new()
## The cloth's lettering: ink alone.
var _lettering: Texture2D = null
## While the cloth is lit: what share of its own lightness the lettering's ink is drawn
## at, and how much of a second coat of it is laid.
var _lit_ink: Vector2 = Vector2(1.0, 0.0)
## The cloth's outline, in pixels from this button's corner.
var _outline: PackedVector2Array = []
## True once its light is put out for good.
var _out: bool = false


## A cloth that says words, with the picture of it lit and its lettering, each cut to the
## box that holds the cloth's outline. lit_ink is how the lettering's ink is drawn while
## the cloth is lit: the share of its own lightness, and how much of a second coat.
func _init(words: String, lit_art: Texture2D, brushed: Texture2D, lit_ink: Vector2) -> void:
	_lit_art = lit_art
	_lettering = brushed
	_lit_ink = lit_ink
	text = words
	theme_type_variation = CommonsTheme.PRIMARY
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# The words are the cloth's own, so the button's are never drawn.
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus", "_disabled"]:
		add_theme_color_override("font%s_color" % state, Color.TRANSPARENT)
	# A page's entrance only fades it: nothing of it grows.
	set_meta(UiMotion.LIFTS, true)
	_behind.draw.connect(_draw_lit)
	_inked.draw.connect(_draw_lettering)
	for layer: Control in [_behind, _inked] as Array[Control]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_behind.queue_redraw)
	button_up.connect(_behind.queue_redraw)


## Hangs the button on a cloth of a painting: its outline, in the parent's pixels.
func hang(outline: PackedVector2Array) -> void:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	_outline = outline.duplicate()
	for index: int in _outline.size():
		_outline[index] -= box.position
	position = box.position
	size = box.size
	for layer: Control in [_behind, _inked] as Array[Control]:
		layer.position = Vector2.ZERO
		layer.size = box.size
		layer.queue_redraw()


## True while the cloth is lit: the pointer or the focus is on it, and its light is not out.
func lit() -> bool:
	return not _out and (_hovered or has_focus())


## How much of the lit picture shows, from 0 to 1, for tests.
func lit_share() -> float:
	return _shown


## The picture of the cloth lit, for tests.
func lit_picture() -> Texture2D:
	return _lit_art


## The cloth's lettering, for tests.
func lettering() -> Texture2D:
	return _lettering


## What draws the lettering, over the lit picture. For tests.
func inked() -> Control:
	return _inked


## How the lettering's ink is drawn now: the share of its own lightness, and how much of
## a second coat is laid. For tests.
func ink_now() -> Vector2:
	return Vector2(lerpf(1.0, _lit_ink.x, _shown), _lit_ink.y * _shown)


## Where the lit picture is drawn, on the screen, for tests.
func picture_on_screen() -> Rect2:
	return _behind.get_global_transform() * Rect2(Vector2.ZERO, _behind.size)


## What the lit picture is drawn in: itself, or darkened while the cloth is held down.
func picture_ink() -> Color:
	return Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN) if is_pressed() else Color.WHITE


## Puts the cloth's light out for good, as when its page is left.
func put_out() -> void:
	_out = true
	_show_state()


## The cloth's outline on the screen, for tests.
func outline_on_screen() -> PackedVector2Array:
	return get_global_transform() * _outline


# A press counts on the cloth, not in the corners of its box.
func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _outline)


func _on_hover(on: bool) -> void:
	_hovered = on
	if on and not _out:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _show_state() -> void:
	var to: float = 1.0 if lit() else 0.0
	if UiMotion.reduced():
		_set_shown(to)
		return
	var tween: Tween = UiMotion.hold(self, LIT_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_shown, _shown, to, RoomKit.ROOM.open_time)


func _set_shown(share: float) -> void:
	_shown = share
	_behind.queue_redraw()
	_inked.queue_redraw()


func _draw_lit() -> void:
	if _shown <= 0.0 or _lit_art == null:
		return
	var box: Rect2 = Rect2(Vector2.ZERO, _behind.size)
	_behind.draw_texture_rect(_lit_art, box, false, Color(picture_ink(), _shown))


func _draw_lettering() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, _inked.size)
	var ink: Vector2 = ink_now()
	_inked.draw_texture_rect(_lettering, box, false, Color(ink.x, ink.x, ink.x))
	if ink.y > 0.0:
		_inked.draw_texture_rect(_lettering, box, false, Color(ink.x, ink.x, ink.x, ink.y))
