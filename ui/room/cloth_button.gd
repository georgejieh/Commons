class_name ClothButton
extends Button
## A button that is a painted cloth in a background picture. At rest it is the painting; on
## hover or focus a lighter lit picture fades in over it, clipped to the cloth's silhouette
## (ClothSilhouette). Its lettering is a separate ink texture drawn over the cloth. The
## button's own text is never drawn; it names the control for focus and screen readers.
## Presses register only on the cloth's outline.

## Metadata key holding the tween that fades the lit picture in.
const LIT_META: StringName = &"cloth_button_lit"

var _hovered: bool = false
## How much of the lit picture shows, from 0 to 1.
var _shown: float = 0.0
## Draws the lit picture, under the lettering.
var _behind: Control = Control.new()
## Clips its children to the cloth's silhouette.
var _clip: Control = Control.new()
var _lit_art: Texture2D = null
## Draws the lettering, over the lit picture.
var _inked: Control = Control.new()
## The lettering as ink alone, and as shown on the lit cloth.
var _lettering: Texture2D = null
var _lit_lettering: Texture2D = null
## Lit lettering ink: brightness as a share of its own (x) and opacity of a second coat (y).
var _lit_ink: Vector2 = Vector2(1.0, 0.0)
## Brightness multiplier of the lit picture.
var _lift: float = 1.0
## Colour the lit picture is drawn in while the button is held down.
var _press: Color = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
## The cloth's outline, in pixels from this button's corner.
var _outline: PackedVector2Array = []
## The cloth's silhouette mask, which the lit picture is clipped to, and its rectangle in
## this button's pixels.
var _silhouette: ImageTexture = null
var _silhouette_at: Rect2 = Rect2()
## True once the light is put out permanently.
var _out: bool = false


## Creates a cloth with the label `words`, its lit picture, its lettering and the lettering
## as the lit cloth shows it. `answer` sets the lit look: lettering brightness (x), second
## coat opacity (y) and lit picture brightness (z). `press` is the lit picture's colour
## while held down.
func _init(
	words: String,
	lit_art: Texture2D,
	brushed: Texture2D,
	lit_brushed: Texture2D,
	answer: Vector3,
	press: Color
) -> void:
	_lit_art = lit_art
	_lettering = brushed
	_lit_lettering = lit_brushed
	_lit_ink = Vector2(answer.x, answer.y)
	_press = press
	_lift = answer.z
	text = words
	theme_type_variation = CommonsTheme.PRIMARY
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# The lettering is part of the cloth, so the button's own text is never drawn.
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus", "_disabled"]:
		add_theme_color_override("font%s_color" % state, Color.TRANSPARENT)
	# A page entrance only fades it, without scaling.
	set_meta(UiMotion.LIFTS, true)
	_behind.draw.connect(_draw_lit)
	_inked.draw.connect(_draw_lettering)
	_clip.draw.connect(_draw_silhouette)
	_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_clip.add_child(_behind)
	for layer: Control in [_clip, _behind, _inked] as Array[Control]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: Control in [_clip, _inked] as Array[Control]:
		add_child(layer)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_behind.queue_redraw)
	button_up.connect(_behind.queue_redraw)


## Places the button on a cloth. `outline` is in the parent's pixels; `painted` is the
## silhouette mask image, covering `lies` in the parent's pixels, which the lit picture is
## clipped to.
func hang(outline: PackedVector2Array, painted: Image, lies: Rect2) -> void:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	_silhouette = ImageTexture.create_from_image(painted)
	_silhouette_at = Rect2(lies.position - box.position, lies.size)
	_outline = outline.duplicate()
	for index: int in _outline.size():
		_outline[index] -= box.position
	position = box.position
	size = box.size
	for layer: Control in [_clip, _behind, _inked] as Array[Control]:
		layer.position = Vector2.ZERO
		layer.size = box.size
		layer.queue_redraw()


## True while the cloth is lit: hovered or focused, and not put out.
func lit() -> bool:
	return not _out and (_hovered or has_focus())


## How much of the lit picture shows, from 0 to 1.
func lit_share() -> float:
	return _shown


## The lit picture.
func lit_picture() -> Texture2D:
	return _lit_art


## The silhouette mask the lit picture is clipped to.
func silhouette() -> Texture2D:
	return _silhouette


## Rectangle of the silhouette, in this button's pixels.
func silhouette_rect() -> Rect2:
	return _silhouette_at


## The cloth's lettering.
func lettering() -> Texture2D:
	return _lettering


## The lettering as shown on the lit cloth.
func lit_lettering() -> Texture2D:
	return _lit_lettering


## The control that draws the lettering.
func inked() -> Control:
	return _inked


## Current lettering ink: brightness share (x) and second coat opacity (y), eased with the
## lit picture.
func ink_now() -> Vector2:
	return Vector2(lerpf(1.0, _lit_ink.x, _shown), _lit_ink.y * _shown)


## Rectangle of the lit picture in screen coordinates.
func picture_on_screen() -> Rect2:
	return _behind.get_global_transform() * Rect2(Vector2.ZERO, _behind.size)


## Colour the lit picture is drawn in: lightened normally, the press colour while held down.
func picture_ink() -> Color:
	return _press if is_pressed() else Color(_lift, _lift, _lift)


## The control that draws the lit picture.
func picture_layer() -> Control:
	return _behind


## The control that clips the lit picture to the silhouette.
func picture_clip() -> Control:
	return _clip


## Turns the lit picture off permanently, as when the page is left.
func put_out() -> void:
	_out = true
	_show_state()


## The cloth's outline in screen coordinates.
func outline_on_screen() -> PackedVector2Array:
	return get_global_transform() * _outline


# A press counts only on the cloth, not in the corners of its box.
func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _outline)


func _on_hover(on: bool) -> void:
	_hovered = on
	if on and not _out:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _show_state() -> void:
	var target: float = 1.0 if lit() else 0.0
	if UiMotion.reduced():
		_set_shown(target)
		return
	var tween: Tween = UiMotion.hold(self, LIT_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_shown, _shown, target, RoomKit.ROOM.open_time)


func _set_shown(share: float) -> void:
	_shown = share
	_behind.queue_redraw()
	_inked.queue_redraw()


func _draw_lit() -> void:
	if _shown <= 0.0 or _lit_art == null:
		return
	var box: Rect2 = Rect2(Vector2.ZERO, _behind.size)
	_behind.draw_texture_rect(_lit_art, box, false, Color(picture_ink(), _shown))


## Draws the lettering, cross-fading to the lit lettering as the lit picture comes in.
func _draw_lettering() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, _inked.size)
	var ink: Vector2 = ink_now()
	if _shown < 1.0:
		_inked.draw_texture_rect(_lettering, box, false, Color(1.0, 1.0, 1.0, 1.0 - _shown))
	if _shown > 0.0:
		_inked.draw_texture_rect(_lit_lettering, box, false, Color(ink.x, ink.x, ink.x, _shown))
		_inked.draw_texture_rect(_lit_lettering, box, false, Color(ink.x, ink.x, ink.x, ink.y))


## Draws the silhouette mask that clips the lit picture.
func _draw_silhouette() -> void:
	if _silhouette != null:
		_clip.draw_texture_rect(_silhouette, _silhouette_at, false)
